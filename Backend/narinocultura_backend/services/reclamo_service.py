"""«Tengo un problema» (V-0037, F, RF46): reclamos, cancelación antes del despacho, retracto y reembolso.

Como lo dicen los Términos (§ Problemas con un pedido, § Cancelar antes del despacho y § Derecho de retracto):
- el comprador reporta un problema desde que paga hasta 5 días hábiles después de la entrega; mientras tanto el envío
  queda EN_RECLAMO y el pago al artista, retenido;
- la administración decide y les avisa a los dos la decisión y su razón. A favor del comprador, reembolsa por Wompi
  y escribe la referencia, o, si el medio de pago no lo permite, le pide al comprador la cuenta para transferirle; a
  favor del artista, el envío vuelve a su estado y su plazo de pago sigue;
- pedir cancelar se acepta solo si el artista ya pasó su plazo de despacho; si no, la acepta el artista o decide la
  administración;
- el retracto se reembolsa cuando el artista confirma que recibió la obra de vuelta.

El reembolso de un envío no toca los de otros artistas de la misma orden: la orden queda REEMBOLSADA cuando todos sus
envíos se cancelaron y no queda ninguno por reembolsar."""
from __future__ import annotations

import logging
from datetime import date, timedelta
from decimal import Decimal

from django.conf import settings
from django.db import transaction
from django.utils import timezone
from rest_framework.exceptions import NotFound

from apps.artworks.models import Artwork
from apps.marketplace.models import Order
from apps.payments.models import Payout
from apps.shipping.models import Claim, ClaimPhoto, ClaimRefundAccount, Shipment, ShippingSettings
from services import shipping_service
from services.notification_service import NotificationService
from services.shipment_service import ShipmentStateError

logger = logging.getLogger("apps.shipping")

S = Shipment.Status
R = Claim.Reason
C = Claim.Status
M = Claim.RefundMethod

MAX_FOTOS = 5
MAX_FOTOS_DEL_ARTISTA = 3

# El motivo que puede elegirse según cómo va el envío: antes de despachar solo se puede cancelar; en camino o listo
# para recoger, que no ha llegado; entregado, cualquiera de los cuatro de los Términos, hasta el fin del plazo
MOTIVOS_POR_ESTADO = {
    S.POR_DESPACHAR: (R.CANCELAR,),
    S.ENVIADO: (R.NO_LLEGO,),
    S.LISTO_PARA_RECOGER: (R.NO_LLEGO,),
    S.ENTREGADO: (R.NO_LLEGO, R.DANADA, R.NO_CORRESPONDE, R.RETRACTO),
}
# El retracto es «sin dar razones» y cancelar no necesita explicación; los demás cuentan qué pasó
SIN_EXPLICACION = (R.RETRACTO, R.CANCELAR)
SIN_RECLAMOS_DE_PRUEBA = "Las compras de prueba del piloto no tienen reclamos."


class ClaimStateError(ShipmentStateError):
    """El reclamo no está en un estado desde el que se pueda hacer eso."""


def motivos(envio: Shipment) -> tuple[str, ...]:
    """Lo que el comprador puede reportar hoy de este envío; vacío si no puede abrir un reclamo."""
    # V-0037 (I): en una compra de prueba no se pagó nada real ni se entrega nada
    if envio.order.status != Order.Status.PAGADO or envio.order.is_pilot_test:
        return ()
    if envio.status == S.ENTREGADO and not shipping_service.en_plazo_de_reclamo(envio):
        return ()
    return MOTIVOS_POR_ESTADO.get(envio.status, ())


def monto(claim: Claim) -> Decimal:
    """Lo que se le devuelve al comprador por este envío: las obras de ese artista y el envío que pagó."""
    envio = claim.shipment
    # Con los renglones de la orden ya cargados (las listas los precargan), no hace otra consulta
    obras = sum((i.price for i in envio.order.items.all() if i.seller_id == envio.seller_id), Decimal("0"))
    return obras + envio.cost


def dias_para_reembolsar(claim: Claim) -> int:
    """Cuántos días quedan de los 30 desde que se pidió el retracto (Ley 1480, art. 47); negativo si ya pasaron."""
    limite = timezone.localtime(claim.created_at).date() + timedelta(days=settings.CLAIM_REFUND_DEADLINE_DAYS)
    return (limite - timezone.localdate()).days


def _dias_habiles_hasta(fin: date) -> int:
    """Cuántos días hábiles hay desde mañana hasta `fin`, incluido."""
    hoy = timezone.localdate()
    return sum(1 for n in range(1, (fin - hoy).days + 1) if shipping_service.es_habil(hoy + timedelta(days=n)))


def direccion_de_devolucion(envio: Shipment) -> str:
    """La de «Envíos» del artista; si no la escribió, la de su punto de entrega."""
    config = ShippingSettings.objects.filter(artist__user_id=envio.seller_id).first()
    if config is None:
        return ""
    return config.return_address or config.pickup_address


def _payload(claim: Claim, **extra) -> dict:
    envio = claim.shipment
    order = envio.order
    return {
        "claim_id": str(claim.id),
        "shipment_id": str(envio.id),
        "order_id": str(order.id),
        "buyer_email": order.buyer_email,
        "buyer_name": order.buyer_name,
        "artist_name": envio.artist_name,
        "artist_email": envio.seller.email if envio.seller else "",
        "reason": claim.reason,
        **extra,
    }


@transaction.atomic
def abrir(*, shipment_id, user, reason: str, description: str = "", photos=()) -> Claim:
    """«Tengo un problema»: el comprador abre un reclamo sobre su envío."""
    envio = (
        Shipment.objects.select_for_update(of=("self",))
        .select_related("order", "seller")
        .filter(id=shipment_id, order__buyer=user)
        .first()
    )
    if envio is None:
        raise NotFound("Envío no encontrado.")
    if envio.status == S.EN_RECLAMO:
        raise ClaimStateError("Ya reportaste un problema con este pedido: te avisamos cuando se resuelva.")
    if envio.status == S.CANCELADO:
        raise ClaimStateError("Este pedido está cancelado.")
    if envio.order.status != Order.Status.PAGADO:
        raise ClaimStateError("Esta orden todavía no está pagada.")
    if envio.order.is_pilot_test:
        raise ClaimStateError(SIN_RECLAMOS_DE_PRUEBA)
    # Lo único que queda sin motivos es un pedido entregado fuera del plazo
    permitidos = motivos(envio)
    if not permitidos:
        raise ClaimStateError("El plazo para reportar un problema con este pedido terminó.")
    if reason not in permitidos:
        raise ClaimStateError(_motivo_no_permitido(envio))
    if reason not in SIN_EXPLICACION and not description.strip():
        raise ClaimStateError("Cuéntanos qué pasó.")
    if reason == R.CANCELAR and photos:
        # Cancelar antes del despacho no necesita pruebas: un cliente que mande fotos escondidas no las deja guardadas
        raise ClaimStateError("Para cancelar no hacen falta fotos.")
    if len(photos) > MAX_FOTOS:
        raise ClaimStateError(f"Puedes adjuntar hasta {MAX_FOTOS} fotos.")

    claim = Claim(
        shipment=envio,
        buyer=user,
        reason=reason,
        description=description.strip(),
        previous_status=envio.status,
    )
    if envio.status == S.POR_DESPACHAR:
        claim.dispatch_days_left = _dias_habiles_hasta(envio.dispatch_due_date)
    if envio.status == S.ENTREGADO:
        claim.hold_days_left = _dias_habiles_hasta(
            shipping_service.fin_del_plazo_de_reclamo(timezone.localdate(envio.delivered_at))
        )
    if reason == R.RETRACTO:
        claim.return_address = direccion_de_devolucion(envio)
    claim.save()
    for foto in photos:
        ClaimPhoto.objects.create(claim=claim, image=foto)
    envio.status = S.EN_RECLAMO
    envio.save(update_fields=["status", "updated_at"])
    if reason == R.CANCELAR and envio.dispatch_due_date < timezone.localdate():
        # Los Términos: si el artista ya pasó su plazo de despacho, se cancela de una vez
        return _cancelar(claim, Claim.DecidedBy.AUTOMATICA)
    _avisar("RECLAMO_ABIERTO", claim, "COMPRADOR", "ARTISTA", user=user)
    return claim


def _motivo_no_permitido(envio: Shipment) -> str:
    if envio.status == S.POR_DESPACHAR:
        return "Tu pedido todavía no sale: puedes pedir cancelarlo."
    if envio.status in (S.ENVIADO, S.LISTO_PARA_RECOGER):
        return "Tu pedido todavía no se ha entregado: puedes reportar que no ha llegado."
    return "Ese motivo no aplica a un pedido entregado."


def _reclamo(claim_id, *, artista=None) -> Claim:
    """El reclamo bloqueado; con `artista`, solo si es el del envío."""
    claim = (
        Claim.objects.select_for_update(of=("self",))
        .select_related("shipment", "shipment__order", "shipment__seller")
        .filter(id=claim_id)
        .first()
    )
    if claim is None or (artista is not None and claim.shipment.seller_id != artista.id):
        raise NotFound("Reclamo no encontrado.")
    return claim


@transaction.atomic
def aceptar_cancelacion(*, claim_id, user) -> Claim:
    """El artista acepta que el comprador cancele antes del despacho."""
    claim = _reclamo(claim_id, artista=user)
    if claim.reason != R.CANCELAR or claim.status != C.ABIERTO:
        raise ClaimStateError("Esta solicitud de cancelación ya se resolvió.")
    return _cancelar(claim, Claim.DecidedBy.ARTISTA)


def _cancelar(claim: Claim, por: str) -> Claim:
    """Cancelación aceptada: el envío no sale, la obra vuelve a estar disponible y falta el reembolso."""
    _anular_envio(claim, obra_de_vuelta=True)
    claim.status = C.POR_REEMBOLSAR
    claim.decided_at = timezone.now()
    claim.decided_by = por
    claim.save(update_fields=["status", "decided_at", "decided_by", "updated_at"])
    _avisar("CANCELACION_ACEPTADA", claim, "COMPRADOR", "ARTISTA")
    return claim


@transaction.atomic
def responder(*, claim_id, user, response: str, photos=()) -> Claim:
    """La versión del artista mientras la administración revisa: texto, fotos o los dos. Volver a responder reemplaza
    el texto; las fotos anteriores se quedan si no llegan nuevas, y si llegan, las reemplazan. En una cancelación no
    aplica: la acepta o decide la administración."""
    claim = _reclamo(claim_id, artista=user)
    if claim.status != C.ABIERTO:
        raise ClaimStateError("Este reclamo ya se resolvió.")
    if claim.reason == R.CANCELAR:
        raise ClaimStateError("En una cancelación puedes aceptarla; si no, la decide la administración.")
    if not response.strip() and not photos:
        raise ClaimStateError("Escribe tu versión o adjunta una foto.")
    if len(photos) > MAX_FOTOS_DEL_ARTISTA:
        raise ClaimStateError(f"Puedes adjuntar hasta {MAX_FOTOS_DEL_ARTISTA} fotos.")
    claim.artist_response = response.strip()
    claim.artist_responded_at = timezone.now()
    claim.save(update_fields=["artist_response", "artist_responded_at", "updated_at"])
    if photos:
        claim.photos.filter(from_artist=True).delete()
    for foto in photos:
        ClaimPhoto.objects.create(claim=claim, image=foto, from_artist=True)
    _avisar("RESPUESTA_DEL_ARTISTA", claim, "ADMINISTRACION", user=user)
    return claim


@transaction.atomic
def escribir_direccion_de_devolucion(*, claim_id, user, address: str) -> Claim:
    """El artista que no tenía dirección de devolución ni punto de entrega la escribe en el reclamo del retracto."""
    claim = _reclamo(claim_id, artista=user)
    if claim.reason != R.RETRACTO or claim.status != C.ABIERTO:
        raise ClaimStateError("Esta devolución ya se resolvió.")
    claim.return_address = address
    claim.save(update_fields=["return_address", "updated_at"])
    _avisar("DIRECCION_DE_DEVOLUCION", claim, "COMPRADOR", user=user)
    return claim


@transaction.atomic
def confirmar_devolucion(*, claim_id, user) -> Claim:
    """Retracto: el artista recibió la obra de vuelta. La obra vuelve a estar disponible y falta el reembolso."""
    claim = _reclamo(claim_id, artista=user)
    if claim.reason != R.RETRACTO or claim.status != C.ABIERTO:
        raise ClaimStateError("Esta devolución ya se resolvió.")
    _anular_envio(claim, obra_de_vuelta=True)
    claim.status = C.POR_REEMBOLSAR
    claim.returned_at = timezone.now()
    claim.save(update_fields=["status", "returned_at", "updated_at"])
    _avisar("DEVOLUCION_RECIBIDA", claim, "COMPRADOR", user=user)
    return claim


@transaction.atomic
def resolver(*, claim_id, admin, a_favor_del_comprador: bool, note: str, refund_method: str = "",
             refund_reference: str = "") -> Claim:
    """La administración decide un reclamo abierto y les avisa a los dos la decisión y su razón. A favor del
    comprador: por Wompi, con la referencia, queda reembolsado; por transferencia, queda por reembolsar hasta que el
    comprador escriba su cuenta y la administración registre la transferencia."""
    claim = _reclamo(claim_id)
    if claim.status != C.ABIERTO:
        raise ClaimStateError("Este reclamo ya se resolvió.")
    claim.decided_at = timezone.now()
    claim.decided_by = Claim.DecidedBy.ADMINISTRACION
    claim.decided_by_admin = admin
    claim.decision_note = note
    if a_favor_del_comprador:
        # La obra vuelve a estar disponible solo si no salió; la que el comprador tiene (o se perdió en el camino) la
        # resuelve la administración con el artista
        _anular_envio(claim, obra_de_vuelta=claim.reason == R.CANCELAR)
        claim.refund_method = refund_method
        if refund_method == M.WOMPI:
            _reembolsado(claim, admin, refund_reference)
        else:
            claim.status = C.POR_REEMBOLSAR
    else:
        claim.status = C.RECHAZADO
        _reanudar(claim)
    claim.save()
    if claim.status == C.REEMBOLSADO:
        _cerrar_orden_reembolsada(claim.shipment.order)
    _avisar("RECLAMO_RESUELTO", claim, "COMPRADOR", "ARTISTA", user=admin)
    return claim


@transaction.atomic
def pedir_cuenta(*, claim_id, admin) -> Claim:
    """El medio de pago no permite devolver el dinero: se le pide al comprador la cuenta para transferirle."""
    claim = _reclamo(claim_id)
    if claim.status != C.POR_REEMBOLSAR:
        raise ClaimStateError("Este reclamo no está por reembolsar.")
    claim.refund_method = M.TRANSFERENCIA
    claim.save(update_fields=["refund_method", "updated_at"])
    _avisar("CUENTA_PARA_REEMBOLSO", claim, "COMPRADOR", user=admin)
    return claim


@transaction.atomic
def escribir_cuenta(*, claim_id, user, datos: dict) -> Claim:
    """El comprador escribe la cuenta donde recibe el reembolso por transferencia, solo cuando se la piden."""
    claim = _reclamo(claim_id)
    if claim.shipment.order.buyer_id != user.id:
        raise NotFound("Reclamo no encontrado.")
    if claim.status != C.POR_REEMBOLSAR or claim.refund_method != M.TRANSFERENCIA:
        raise ClaimStateError("Este reembolso no necesita una cuenta.")
    ClaimRefundAccount.objects.update_or_create(claim=claim, defaults=datos)
    return claim


@transaction.atomic
def registrar_reembolso(*, claim_id, admin, refund_method: str, refund_reference: str) -> Claim:
    """La administración hizo el reembolso (por Wompi o por transferencia) y escribe su referencia."""
    claim = _reclamo(claim_id)
    if claim.status != C.POR_REEMBOLSAR:
        raise ClaimStateError(
            "Este reclamo ya está reembolsado." if claim.status == C.REEMBOLSADO else "Este reclamo no está por reembolsar."
        )
    cuenta = ClaimRefundAccount.objects.filter(claim=claim).first()
    if refund_method == M.TRANSFERENCIA and cuenta is None:
        raise ClaimStateError("El comprador todavía no escribe la cuenta para el reembolso.")
    claim.refund_method = refund_method
    _reembolsado(claim, admin, refund_reference)
    claim.save(update_fields=["status", "refund_method", "refunded_at", "refund_reference", "refunded_by", "updated_at"])
    if cuenta is not None:
        cuenta.ocultar()
    _cerrar_orden_reembolsada(claim.shipment.order)
    _avisar("REEMBOLSO_HECHO", claim, "COMPRADOR", user=admin)
    return claim


def _reembolsado(claim: Claim, admin, referencia: str) -> None:
    claim.status = C.REEMBOLSADO
    claim.refunded_at = timezone.now()
    claim.refund_reference = referencia
    claim.refunded_by = admin


def _avisar(tipo: str, claim: Claim, *para: str, user=None) -> None:
    """Un registro por persona, para que a cada una le llegue su correo; la administración lo ve en la bandeja."""
    for quien in para:
        NotificationService.send(tipo, _payload(claim, para=quien), user=user)


def _anular_envio(claim: Claim, *, obra_de_vuelta: bool) -> None:
    """El envío queda cancelado y la liquidación del artista, anulada. Una que ya se le pagó no se toca: se registra
    para que la administración la resuelva con él."""
    envio = claim.shipment
    envio.status = S.CANCELADO
    envio.save(update_fields=["status", "updated_at"])
    liquidaciones = Payout.objects.filter(order_id=envio.order_id, artist_id=envio.seller_id)
    if liquidaciones.filter(status=Payout.Status.PAGADA).exists():
        logger.warning("El reclamo %s se reembolsa con la liquidación ya pagada al artista: requiere revisión manual",
                       claim.id)
    liquidaciones.filter(status__in=(Payout.Status.RETENIDA, Payout.Status.PENDIENTE)).update(
        status=Payout.Status.ANULADA, updated_at=timezone.now()
    )
    if obra_de_vuelta:
        obras = envio.order.items.filter(seller_id=envio.seller_id).values_list("artwork_id", flat=True)
        Artwork.objects.filter(id__in=obras, status=Artwork.Status.VENDIDA).update(
            status=Artwork.Status.DISPONIBLE, updated_at=timezone.now()
        )


def _reanudar(claim: Claim) -> None:
    """A favor del artista: el envío vuelve a como estaba, y el plazo que corría (el del despacho o el del pago) sigue
    con los días hábiles que le faltaban."""
    envio = claim.shipment
    envio.status = claim.previous_status
    campos = ["status", "updated_at"]
    if claim.previous_status == S.POR_DESPACHAR:
        # Una cancelación rechazada: el plazo de despacho sigue desde hoy con los días hábiles que le faltaban, y los
        # recordatorios vuelven a salir para el plazo nuevo
        envio.dispatch_due_date = shipping_service.sumar_dias_habiles(timezone.localdate(), claim.dispatch_days_left)
        envio.dispatch_reminder_sent_at = None
        envio.dispatch_due_reminder_sent_at = None
        campos += ["dispatch_due_date", "dispatch_reminder_sent_at", "dispatch_due_reminder_sent_at"]
    envio.save(update_fields=campos)
    if claim.previous_status == S.ENTREGADO:
        fin = shipping_service.sumar_dias_habiles(timezone.localdate(), claim.hold_days_left)
        libera = fin + timedelta(days=1)
        Payout.objects.filter(
            order_id=envio.order_id, artist_id=envio.seller_id, status=Payout.Status.RETENIDA
        ).update(release_at=libera, updated_at=timezone.now())


def _cerrar_orden_reembolsada(order: Order) -> None:
    """La orden pasa a REEMBOLSADA cuando todos sus envíos se cancelaron y no queda ninguno por reembolsar."""
    envios = order.shipments.all()
    if envios.exclude(status=S.CANCELADO).exists():
        return
    if Claim.objects.filter(shipment__order=order, status=C.POR_REEMBOLSAR).exists():
        return
    Order.objects.filter(id=order.id, status=Order.Status.PAGADO).update(
        status=Order.Status.REEMBOLSADO, updated_at=timezone.now()
    )


# ---- Tarea periódica (Celery Beat) ----


@transaction.atomic
def avisar_retractos_sin_devolucion() -> int:
    """Un retracto sin la devolución confirmada a los `CLAIM_RETURN_ALERT_DAYS` días: aviso a la administración, para
    reembolsar dentro de los 30 días que prometen los Términos."""
    limite = timezone.now() - timedelta(days=settings.CLAIM_RETURN_ALERT_DAYS)
    avisos = 0
    for claim in (
        Claim.objects.select_for_update(of=("self",))
        .select_related("shipment", "shipment__order", "shipment__seller")
        .filter(reason=R.RETRACTO, status=C.ABIERTO, created_at__lte=limite, return_alert_sent_at=None)
    ):
        claim.return_alert_sent_at = timezone.now()
        claim.save(update_fields=["return_alert_sent_at", "updated_at"])
        _avisar("RETRACTO_SIN_DEVOLUCION", claim, "ADMINISTRACION")
        avisos += 1
    return avisos
