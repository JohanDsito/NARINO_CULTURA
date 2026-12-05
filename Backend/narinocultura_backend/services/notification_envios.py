"""Avisos de la entrega de las compras (V-0037): qué dice cada paso del envío y a quién, en la bandeja (con push) y
por correo. Los textos están una sola vez aquí y los usan los dos canales.

Cada registro manda un correo a una sola persona, la principal de ese paso; las demás lo ven en su bandeja."""
from __future__ import annotations

from dataclasses import dataclass, field

from django.conf import settings
from django.contrib.auth import get_user_model
from django.utils import formats
from django.utils.dateparse import parse_date

from utils.money import format_price


@dataclass(frozen=True)
class Aviso:
    user_id: object
    email: str
    name: str
    title: str
    body: str
    url: str
    details: list = field(default_factory=list)


def _fecha(valor: str) -> str:
    dia = parse_date(valor or "")
    return formats.date_format(dia, r"j \d\e F").lower() if dia else ""


def _envio(payload):
    from apps.shipping.models import Shipment

    return Shipment.objects.select_related("order", "seller").filter(id=payload.get("shipment_id")).first()


def _comprador(envio, title, body, details=()) -> Aviso:
    order = envio.order
    return Aviso(order.buyer_id, order.buyer_email, order.buyer_name, title, body, "/orders", list(details))


def _artista(envio, title, body, details=()) -> Aviso:
    seller = envio.seller
    return Aviso(envio.seller_id, seller.email if seller else "", envio.artist_name, title, body, "/dashboard/sales",
                 list(details))


def _referencia(envio) -> tuple[str, str]:
    return ("Pedido", str(envio.order_id)[:8].upper())


def avisos(tipo: str, payload: dict) -> list[Aviso]:
    """La lista de avisos de un paso; el primero es el que va por correo."""
    if tipo == "PAYOUT_RELEASED":
        return _pago_liberado(payload)
    envio = _envio(payload)
    if envio is None:
        return []
    return CONSTRUCTORES[tipo](envio, payload)


def _enviado(envio, payload):
    guia = f"{envio.get_carrier_display()}, guía {envio.tracking_number}"
    return [_comprador(
        envio, "Tu obra va en camino",
        f"{envio.artist_name} envió tu pedido por {guia}.",
        [("Transportadora", envio.get_carrier_display()), ("Número de guía", envio.tracking_number), _referencia(envio)],
    )]


def _listo(envio, payload):
    return [_comprador(
        envio, "Tu obra está lista para recoger",
        f"Recógela en {_lugar(envio)}. Muestra el código de entrega que está en tu pedido.",
        [("Dónde", envio.pickup_address), ("Horario", envio.pickup_schedule or "—"), _referencia(envio)],
    )]


def _entregado(envio, payload):
    libera = _fecha(payload.get("release_at", ""))
    avisos_ = [_artista(
        envio, "Entregaste una venta",
        f"El pedido {_referencia(envio)[1]} quedó entregado. Tu pago se libera el {libera}, si no hay reclamos.",
        [("Se libera el", libera), _referencia(envio)],
    )]
    if payload.get("confirmed_by") != "COMPRADOR":
        quien = (
            "el artista con tu código" if payload.get("confirmed_by") == "ARTISTA"
            else f"la plataforma, a los {settings.SHIPMENT_AUTO_CONFIRM_DAYS} días del envío"
        )
        avisos_.append(_comprador(
            envio, "Tu pedido quedó entregado",
            f"Lo confirmó {quien}. Si hay un problema con tu obra, avísanos desde tu pedido.",
        ))
    return avisos_


def _recordatorio_despacho(envio, payload):
    cuando = payload.get("cuando", "hoy")
    accion = "Despacha" if envio.method == "ENVIO" else "Deja lista para recoger"
    return [_artista(
        envio, f"{accion} tu venta {cuando}",
        f"El plazo para el pedido {_referencia(envio)[1]} vence {cuando}, {_fecha(payload.get('dispatch_due_date', ''))}.",
        [("Plazo", _fecha(payload.get("dispatch_due_date", ""))), _referencia(envio)],
    )]


def _atrasado(envio, payload):
    admins = get_user_model().objects.filter(role="ADMINISTRADOR", is_active=True).values_list("id", flat=True)
    texto = f"{envio.artist_name} no ha despachado el pedido {_referencia(envio)[1]} y su plazo venció el {_fecha(payload.get('dispatch_due_date', ''))}."
    return [
        _comprador(envio, "Tu pedido está atrasado", f"{texto} Ya le avisamos a la administración.", [_referencia(envio)]),
        *(Aviso(admin_id, "", "", "Un envío está atrasado", texto, "/admin/transactions") for admin_id in admins),
    ]


def _confirmar(envio, payload):
    return [_comprador(
        envio, "¿Ya recibiste tu obra?",
        "Si ya llegó, márcala como recibida en tu pedido. Si no nos dices nada, la daremos por entregada en "
        f"{settings.SHIPMENT_AUTO_CONFIRM_DAYS - settings.SHIPMENT_CONFIRM_REMINDER_DAYS} días.",
        [_referencia(envio)],
    )]


def _lugar(envio) -> str:
    return envio.pickup_address + (f" ({envio.pickup_schedule})" if envio.pickup_schedule else "")


def _sin_recoger(envio, payload):
    return [_comprador(
        envio, "Tu obra te espera",
        f"Tu pedido {_referencia(envio)[1]} está listo para recoger en {_lugar(envio)}. Lleva el código de entrega que "
        "está en tu pedido.",
        [("Dónde", envio.pickup_address), ("Horario", envio.pickup_schedule or "—"), _referencia(envio)],
    )]


def _sin_recoger_admin(envio, payload):
    admins = get_user_model().objects.filter(role="ADMINISTRADOR", is_active=True).values_list("id", flat=True)
    dias = settings.SHIPMENT_PICKUP_STALE_BUSINESS_DAYS
    texto = (
        f"El pedido {_referencia(envio)[1]} de {envio.artist_name} lleva {dias} días hábiles listo para recoger en "
        f"{envio.pickup_address} y nadie lo ha recogido."
    )
    return [
        _comprador(
            envio, "Tu obra sigue sin recoger",
            f"Tu pedido {_referencia(envio)[1]} lleva {dias} días hábiles listo para recoger en {_lugar(envio)}. "
            "Le avisamos a la administración para ayudarte a resolverlo.",
            [("Dónde", envio.pickup_address), _referencia(envio)],
        ),
        *(Aviso(admin_id, "", "", "Un pedido sigue sin recoger", texto, "/admin/transactions") for admin_id in admins),
    ]


def _pago_liberado(payload):
    from apps.payments.models import Payout

    payout = Payout.objects.select_related("artist").filter(id=payload.get("payout_id")).first()
    if payout is None:
        return []
    monto = format_price(payout.net_amount)
    return [Aviso(
        payout.artist_id, payout.artist.email if payout.artist else "", payout.artist_name, "Tu pago quedó por pagar",
        f"Pasó el plazo de tu venta del pedido {str(payout.order_id)[:8].upper()} sin reclamos: te vamos a transferir {monto}.",
        "/dashboard/payouts",
        [("Valor", monto), ("Pedido", str(payout.order_id)[:8].upper())],
    )]


CONSTRUCTORES = {
    "SHIPMENT_SHIPPED": _enviado,
    "SHIPMENT_READY": _listo,
    "SHIPMENT_DELIVERED": _entregado,
    "SHIPMENT_DISPATCH_REMINDER": _recordatorio_despacho,
    "SHIPMENT_LATE": _atrasado,
    "SHIPMENT_CONFIRM_REMINDER": _confirmar,
    "SHIPMENT_PICKUP_REMINDER": _sin_recoger,
    "SHIPMENT_PICKUP_STALE": _sin_recoger_admin,
}
TIPOS = (*CONSTRUCTORES, "PAYOUT_RELEASED")
