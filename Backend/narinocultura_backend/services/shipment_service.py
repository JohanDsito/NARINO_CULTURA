"""El envío después del pago (V-0037, RF45 y RF47): despacharlo, dejarlo listo para recoger, entregarlo y los avisos
automáticos; y la liberación del pago al artista cuando la obra se entregó y pasó el plazo del retracto.

Solo cambian de estado los envíos de órdenes PAGADAS, y solo quien puede hacerlo: el artista despacha, deja lista
para recoger y confirma la entrega con el código; el comprador confirma que la recibió."""
from __future__ import annotations

import logging
from datetime import timedelta

from django.conf import settings
from django.db import transaction
from django.utils import timezone
from rest_framework.exceptions import NotFound

from apps.marketplace.models import Order
from apps.payments.models import Payout
from apps.shipping.models import ConfirmedBy, DeliveryMethod, Shipment
from services import shipping_service
from services.notification_service import NotificationService

logger = logging.getLogger("apps.shipping")

S = Shipment.Status


class ShipmentStateError(ValueError):
    """El envío no está en un estado desde el que se pueda hacer eso."""


def _envio(shipment_id, *, user, como: str) -> Shipment:
    """El envío bloqueado para cambiarlo, si `user` es su artista (`como="artista"`) o su comprador."""
    envio = (
        Shipment.objects.select_for_update(of=("self",))
        .select_related("order", "order__buyer", "seller")
        .filter(id=shipment_id)
        .first()
    )
    if envio is None:
        raise NotFound("Envío no encontrado.")
    duenio = envio.seller_id if como == "artista" else envio.order.buyer_id
    if duenio != user.id:
        raise NotFound("Envío no encontrado.")
    if envio.order.status != Order.Status.PAGADO:
        raise ShipmentStateError("Esta orden todavía no está pagada.")
    if envio.status == S.EN_RECLAMO:
        # V-0037 (F): mientras hay un reclamo, el envío no avanza; se resuelve primero
        raise ShipmentStateError(
            "Este pedido tiene un reclamo abierto: respóndelo en tu venta o espera la decisión de la administración."
            if como == "artista"
            else "Ya reportaste un problema con este pedido: te avisamos cuando se resuelva."
        )
    return envio


def _payload(envio: Shipment, **extra) -> dict:
    order = envio.order
    return {
        "shipment_id": str(envio.id),
        "order_id": str(order.id),
        "buyer_email": order.buyer_email,
        "buyer_name": order.buyer_name,
        "artist_name": envio.artist_name,
        "artist_email": envio.seller.email if envio.seller else "",
        **extra,
    }


@transaction.atomic
def marcar_enviado(*, shipment_id, user, carrier: str, tracking_number: str, tracking_url: str = "", proof_image=None):
    envio = _envio(shipment_id, user=user, como="artista")
    if envio.method != DeliveryMethod.ENVIO:
        raise ShipmentStateError("Este pedido se recoge en persona: márcalo como «Lista para recoger».")
    if envio.status != S.POR_DESPACHAR:
        raise ShipmentStateError("Este envío ya se despachó.")
    envio.status = S.ENVIADO
    envio.carrier = carrier
    envio.tracking_number = tracking_number
    envio.tracking_url = tracking_url
    if proof_image is not None:
        envio.proof_image = proof_image
    envio.shipped_at = timezone.now()
    envio.save()
    NotificationService.send("SHIPMENT_SHIPPED", _payload(envio), user=user)
    return envio


@transaction.atomic
def marcar_listo(*, shipment_id, user):
    envio = _envio(shipment_id, user=user, como="artista")
    if envio.method != DeliveryMethod.RECOGER:
        raise ShipmentStateError("Este pedido va por transportadora: márcalo como enviado con la guía.")
    if envio.status != S.POR_DESPACHAR:
        raise ShipmentStateError("Este pedido ya está listo para recoger.")
    envio.status = S.LISTO_PARA_RECOGER
    envio.ready_at = timezone.now()
    envio.save(update_fields=["status", "ready_at", "updated_at"])
    NotificationService.send("SHIPMENT_READY", _payload(envio), user=user)
    return envio


@transaction.atomic
def confirmar_con_codigo(*, shipment_id, user, code: str):
    """El artista entrega en persona y escribe el código que le dice el comprador."""
    envio = _envio(shipment_id, user=user, como="artista")
    if envio.status != S.LISTO_PARA_RECOGER:
        raise ShipmentStateError("Primero marca el pedido como «Lista para recoger».")
    if code.strip().upper() != envio.pickup_code:
        raise ShipmentStateError("El código no coincide. Pídele al comprador el código de 6 caracteres de su pedido.")
    return _entregar(envio, ConfirmedBy.ARTISTA, actor=user)


@transaction.atomic
def confirmar_recibido(*, shipment_id, user):
    """«Recibí mi obra»: el comprador confirma la entrega."""
    envio = _envio(shipment_id, user=user, como="comprador")
    if envio.status not in (S.ENVIADO, S.LISTO_PARA_RECOGER):
        raise ShipmentStateError("Este pedido todavía no se ha enviado." if envio.status == S.POR_DESPACHAR
                                 else "Este pedido ya no se puede marcar como recibido.")
    return _entregar(envio, ConfirmedBy.COMPRADOR, actor=user)


def _entregar(envio: Shipment, por: str, *, actor=None) -> Shipment:
    """La obra llegó: corre el plazo del retracto y, al terminar, el pago al artista queda por pagar."""
    envio.status = S.ENTREGADO
    envio.delivered_at = timezone.now()
    envio.delivery_confirmed_by = por
    envio.save(update_fields=["status", "delivered_at", "delivery_confirmed_by", "updated_at"])
    libera = shipping_service.fecha_de_liberacion(timezone.localdate(envio.delivered_at))
    Payout.objects.filter(order=envio.order, artist=envio.seller, status=Payout.Status.RETENIDA).update(
        release_at=libera, updated_at=timezone.now()
    )
    NotificationService.send(
        "SHIPMENT_DELIVERED", _payload(envio, confirmed_by=por, release_at=libera.isoformat()), user=actor
    )
    return envio


# ---- Tareas periódicas (Celery Beat) ----


def _por_avisar(**filtros):
    """Los envíos de un aviso periódico, bloqueados: si dos corridas de Beat se cruzan, la segunda espera y ya no ve
    los que la primera marcó como avisados (PostgreSQL vuelve a evaluar el filtro sobre la fila bloqueada). Una compra
    de prueba del piloto no se despacha ni se recoge: no recuerda, no avisa ni se da por entregada (V-0037, I)."""
    return (
        Shipment.objects.select_for_update(of=("self",))
        .select_related("order", "seller")
        .filter(order__is_pilot_test=False, **filtros)
    )


@transaction.atomic
def recordar_despachos() -> int:
    """Al artista, un día hábil antes del plazo de despacho y el mismo día."""
    hoy = timezone.localdate()
    manana = shipping_service.sumar_dias_habiles(hoy, 1)
    avisos = 0
    pendientes = {"status": S.POR_DESPACHAR, "order__status": Order.Status.PAGADO}
    for envio in _por_avisar(**pendientes, dispatch_due_date=manana, dispatch_reminder_sent_at=None):
        _avisar(envio, "SHIPMENT_DISPATCH_REMINDER", "dispatch_reminder_sent_at", cuando="mañana")
        avisos += 1
    for envio in _por_avisar(**pendientes, dispatch_due_date__lte=hoy, dispatch_due_reminder_sent_at=None):
        _avisar(envio, "SHIPMENT_DISPATCH_REMINDER", "dispatch_due_reminder_sent_at", cuando="hoy")
        avisos += 1
    return avisos


@transaction.atomic
def avisar_atrasados() -> int:
    """Pasados 2 días hábiles del plazo sin despachar: aviso al admin y al comprador, que ya puede cancelar."""
    hoy = timezone.localdate()
    avisos = 0
    for envio in _por_avisar(
        status=S.POR_DESPACHAR, order__status=Order.Status.PAGADO, dispatch_due_date__lt=hoy, late_notified_at=None
    ):
        if shipping_service.sumar_dias_habiles(envio.dispatch_due_date, settings.SHIPMENT_LATE_BUSINESS_DAYS) <= hoy:
            _avisar(envio, "SHIPMENT_LATE", "late_notified_at")
            avisos += 1
    return avisos


@transaction.atomic
def avisar_sin_recoger() -> int:
    """Un pedido listo para recoger que nadie recoge no se da por entregado: sin el código no hay prueba. A los 5 días
    hábiles de quedar listo se le recuerda al comprador; a los 10, se avisa a la administración para resolverlo."""
    hoy = timezone.localdate()
    reglas = (
        ("SHIPMENT_PICKUP_REMINDER", "pickup_reminder_sent_at", settings.SHIPMENT_PICKUP_REMINDER_BUSINESS_DAYS),
        ("SHIPMENT_PICKUP_STALE", "pickup_stale_notified_at", settings.SHIPMENT_PICKUP_STALE_BUSINESS_DAYS),
    )
    avisos = 0
    for tipo, marca, dias in reglas:
        # Un día hábil dura al menos un día: los que quedaron listos hace menos de `dias` días ni se miran
        for envio in _por_avisar(
            status=S.LISTO_PARA_RECOGER,
            order__status=Order.Status.PAGADO,
            ready_at__lte=timezone.now() - timedelta(days=dias),
            **{marca: None},
        ):
            if shipping_service.sumar_dias_habiles(timezone.localdate(envio.ready_at), dias) <= hoy:
                _avisar(envio, tipo, marca)
                avisos += 1
    return avisos


@transaction.atomic
def confirmar_entregas_vencidas() -> int:
    """Envíos sin confirmar: al día 5 de enviados, recordatorio al comprador; al día 7, la entrega se da por hecha
    si no hay reclamo (un envío EN_RECLAMO no está ENVIADO)."""
    ahora = timezone.now()
    hechos = 0
    for envio in _por_avisar(
        status=S.ENVIADO,
        shipped_at__lte=ahora - timedelta(days=settings.SHIPMENT_CONFIRM_REMINDER_DAYS),
        shipped_at__gt=ahora - timedelta(days=settings.SHIPMENT_AUTO_CONFIRM_DAYS),
        confirm_reminder_sent_at=None,
    ):
        _avisar(envio, "SHIPMENT_CONFIRM_REMINDER", "confirm_reminder_sent_at")
    # Bloqueados: un «Recibí mi obra» al mismo tiempo espera y después ya no los ve ENVIADOS
    for envio in _por_avisar(status=S.ENVIADO, shipped_at__lte=ahora - timedelta(days=settings.SHIPMENT_AUTO_CONFIRM_DAYS)):
        _entregar(envio, ConfirmedBy.AUTOMATICA)
        hechos += 1
    return hechos


def liberar_pagos() -> int:
    """Las liquidaciones RETENIDAS cuyo plazo terminó, y cuyo envío está entregado y sin reclamo, quedan por pagar."""
    hoy = timezone.localdate()
    liberadas = 0
    for payout in Payout.objects.select_related("order", "artist").filter(
        status=Payout.Status.RETENIDA, release_at__lte=hoy
    ):
        with transaction.atomic():
            bloqueada = Payout.objects.select_for_update(of=("self",)).get(id=payout.id)
            envio = Shipment.objects.filter(order_id=bloqueada.order_id, seller_id=bloqueada.artist_id).first()
            if bloqueada.status != Payout.Status.RETENIDA or envio is None or envio.status != S.ENTREGADO:
                continue
            bloqueada.status = Payout.Status.PENDIENTE
            bloqueada.save(update_fields=["status", "updated_at"])
            NotificationService.send(
                "PAYOUT_RELEASED",
                {
                    "payout_id": str(bloqueada.id),
                    "order_id": str(bloqueada.order_id),
                    "artist_email": payout.artist.email if payout.artist else "",
                    "artist_name": bloqueada.artist_name,
                    "net_amount": str(bloqueada.net_amount),
                },
            )
            liberadas += 1
    return liberadas


def _avisar(envio: Shipment, tipo: str, marca: str, **extra) -> None:
    """Marca el aviso como enviado y lo envía. El envío viene bloqueado (`_por_avisar`)."""
    setattr(envio, marca, timezone.now())
    envio.save(update_fields=[marca, "updated_at"])
    plazo = envio.dispatch_due_date.isoformat() if envio.dispatch_due_date else ""
    NotificationService.send(tipo, _payload(envio, dispatch_due_date=plazo, **extra))
