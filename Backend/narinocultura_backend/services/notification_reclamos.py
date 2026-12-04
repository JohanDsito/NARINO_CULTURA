"""Avisos de los reclamos (V-0037, F, RF46): qué dice cada paso de «Tengo un problema» y a quién, en la bandeja (con
push) y por correo. Los textos están una sola vez aquí y los usan los dos canales, como los del envío.

Cada registro lleva `para` (COMPRADOR, ARTISTA o ADMINISTRACION): su correo va a esa persona y, en los pasos que la
administración tiene que atender, el registro del artista o del comprador suma el aviso a la bandeja de los
administradores."""
from __future__ import annotations

from datetime import timedelta

from django.conf import settings
from django.contrib.auth import get_user_model
from django.utils import formats, timezone

from services.notification_envios import Aviso
from utils.money import format_price

CORREO_DEL_EQUIPO = "narinocultura@gmail.com"
PANEL = "/admin/claims"


def _reclamo(payload):
    from apps.shipping.models import Claim

    return (
        Claim.objects.select_related("shipment", "shipment__order", "shipment__seller")
        .filter(id=payload.get("claim_id"))
        .first()
    )


def avisos(tipo: str, payload: dict) -> list[Aviso]:
    """La lista de avisos de un paso; el primero es el que va por correo."""
    claim = _reclamo(payload)
    if claim is None:
        return []
    return CONSTRUCTORES[tipo](claim, payload.get("para", "COMPRADOR"))


def _pedido(claim) -> str:
    return str(claim.shipment.order_id)[:8].upper()


def _monto(claim) -> str:
    from services.reclamo_service import monto

    return format_price(monto(claim))


def _comprador(claim, title, body, details=()) -> Aviso:
    order = claim.shipment.order
    return Aviso(order.buyer_id, order.buyer_email, order.buyer_name, title, body, "/orders",
                 [*details, ("Pedido", _pedido(claim))])


def _artista(claim, title, body, details=()) -> Aviso:
    envio = claim.shipment
    seller = envio.seller
    return Aviso(envio.seller_id, seller.email if seller else "", envio.artist_name, title, body, "/dashboard/sales",
                 [*details, ("Pedido", _pedido(claim))])


def _administracion(title, body) -> list[Aviso]:
    admins = get_user_model().objects.filter(role="ADMINISTRADOR", is_active=True).values_list("id", flat=True)
    return [Aviso(admin_id, "", "", title, body, PANEL) for admin_id in admins]


def _motivo(claim) -> str:
    return claim.get_reason_display()


def _devolver_a(claim) -> str:
    return (
        f"Devuelve la obra a {claim.return_address}. El envío de la devolución lo pagas tú, como dice la ley. Te "
        f"devolvemos {_monto(claim)}, incluido el envío, cuando {claim.shipment.artist_name} confirme que la recibió."
    )


def _abierto(claim, para):
    R = claim.Reason
    artista = claim.shipment.artist_name
    comprador = claim.shipment.order.buyer_name
    if para == "COMPRADOR":
        if claim.reason == R.CANCELAR:
            return [_comprador(
                claim, "Recibimos tu solicitud de cancelación",
                f"Le pedimos a {artista} que acepte cancelar tu pedido. Si no responde, la administración decide. Te "
                "avisamos.",
            )]
        if claim.reason == R.RETRACTO:
            if claim.return_address:
                return [_comprador(claim, "Cómo devolver tu obra", _devolver_a(claim),
                                   [("Dirección de devolución", claim.return_address)])]
            return [_comprador(
                claim, "Recibimos tu devolución",
                f"{artista} nos va a dar la dirección para devolver la obra: te la enviamos apenas la tengamos.",
            )]
        return [_comprador(
            claim, "Recibimos tu reporte",
            f"Reportaste «{_motivo(claim)}». La administración lo revisa y te avisa la decisión. Mientras tanto, el "
            "pago al artista queda retenido.",
        )]
    if claim.reason == R.CANCELAR:
        principal = _artista(
            claim, "Te piden cancelar un pedido",
            f"{comprador} pidió cancelar su pedido antes del despacho. No lo despaches todavía: si aceptas en «Mis "
            "ventas», la obra vuelve a estar disponible; si no, la administración decide.",
        )
    elif claim.reason == R.RETRACTO:
        donde = (
            f"Le dimos tu dirección de devolución: {claim.return_address}. Cuando la recibas, márcalo en «Mis ventas»."
            if claim.return_address
            else "Escribe en «Mis ventas» a dónde te la devuelven, para dársela."
        )
        principal = _artista(claim, "Te van a devolver una obra",
                             f"{comprador} ejerció el derecho de retracto. {donde}")
    else:
        principal = _artista(
            claim, "Un comprador reportó un problema",
            f"{comprador} reportó «{_motivo(claim)}». La administración lo revisa y te avisa la decisión. Mientras "
            "tanto, tu pago de esa venta queda retenido.",
        )
    return [principal, *_administracion(
        "Reclamo nuevo", f"{comprador} reportó «{_motivo(claim)}» con el pedido {_pedido(claim)} de {artista}."
    )]


def _cancelacion(claim, para):
    automatica = claim.decided_by == claim.DecidedBy.AUTOMATICA
    artista = claim.shipment.artist_name
    if para == "COMPRADOR":
        porque = (f"{artista} pasó su plazo de despacho, así que cancelamos tu pedido."
                  if automatica else f"{artista} aceptó cancelar tu pedido.")
        return [_comprador(claim, "Cancelamos tu pedido",
                           f"{porque} Te devolvemos {_monto(claim)} y te enviamos la referencia.")]
    porque = ("Pasó tu plazo de despacho y el comprador pidió cancelar el pedido: no lo despaches."
              if automatica else "Aceptaste cancelar el pedido: no lo despaches.")
    return [
        _artista(claim, "Se canceló un pedido", f"{porque} La obra vuelve a estar disponible."),
        *_administracion("Cancelación por reembolsar",
                         f"Se canceló el pedido {_pedido(claim)} de {artista}: reembolsa {_monto(claim)} al comprador."),
    ]


def _respuesta(claim, para):
    return _administracion(
        "El artista respondió un reclamo",
        f"{claim.shipment.artist_name} respondió el reclamo «{_motivo(claim)}» del pedido {_pedido(claim)}.",
    )


def _direccion(claim, para):
    return [_comprador(claim, "Cómo devolver tu obra", _devolver_a(claim),
                       [("Dirección de devolución", claim.return_address)])]


def _devolucion_recibida(claim, para):
    artista = claim.shipment.artist_name
    return [
        _comprador(claim, "El artista recibió tu devolución",
                   f"{artista} confirmó que recibió la obra. Te devolvemos {_monto(claim)} y te enviamos la referencia."),
        *_administracion("Retracto por reembolsar",
                         f"{artista} recibió la devolución del pedido {_pedido(claim)}: reembolsa {_monto(claim)} al "
                         "comprador."),
    ]


def _medio(claim) -> str:
    if claim.refund_method == claim.RefundMethod.WOMPI:
        return "por Wompi, al mismo medio con que pagaste"
    # Por transferencia solo se registra con la cuenta escrita (`registrar_reembolso`)
    return f"por transferencia a {claim.refund_account.cuenta()}"


def _resuelto(claim, para):
    C = claim.Status
    razon = [("Razón", claim.decision_note)]
    if para == "COMPRADOR":
        if claim.status == C.RECHAZADO:
            return [_comprador(
                claim, "Tu reclamo se resolvió a favor del artista",
                f"La administración revisó tu reporte y lo resolvió a favor de {claim.shipment.artist_name}. Si quieres "
                f"aclararlo, escríbenos a {CORREO_DEL_EQUIPO}.", razon,
            )]
        if claim.status == C.REEMBOLSADO:
            return [_comprador(
                claim, "Tu reclamo se resolvió a tu favor",
                f"Te devolvimos {_monto(claim)} {_medio(claim)}.",
                [*razon, ("Referencia del reembolso", claim.refund_reference)],
            )]
        return [_comprador(
            claim, "Tu reclamo se resolvió a tu favor",
            f"Te devolvemos {_monto(claim)} por transferencia: escribe en tu pedido la cuenta donde quieres recibirlo.",
            razon,
        )]
    if claim.status == C.RECHAZADO:
        return [_artista(claim, "Un reclamo se resolvió a tu favor",
                         "La administración revisó el reporte del comprador: tu pago de esa venta sigue su curso.", razon)]
    return [_artista(claim, "Un reclamo se resolvió a favor del comprador",
                     "La administración revisó el reporte del comprador: le devolvemos su dinero y tu pago de esa venta "
                     "se anuló.", razon)]


def _pedir_cuenta(claim, para):
    return [_comprador(
        claim, "Escribe la cuenta para tu reembolso",
        f"Tu medio de pago no permite devolverte el dinero por Wompi. Escribe en tu pedido la cuenta donde quieres "
        f"recibir {_monto(claim)}.",
    )]


def _reembolso(claim, para):
    return [_comprador(
        claim, "Te devolvimos tu dinero", f"Te devolvimos {_monto(claim)} {_medio(claim)}.",
        [("Referencia del reembolso", claim.refund_reference)],
    )]


def _retracto_sin_devolucion(claim, para):
    limite = timezone.localtime(claim.created_at).date() + timedelta(days=settings.CLAIM_REFUND_DEADLINE_DAYS)
    fecha = formats.date_format(limite, r"j \d\e F").lower()
    texto = (
        f"El comprador pidió devolver la obra del pedido {_pedido(claim)} hace {settings.CLAIM_RETURN_ALERT_DAYS} días "
        f"y {claim.shipment.artist_name} no ha confirmado que la recibió. Hay que reembolsar a más tardar el {fecha}."
    )
    titulo = "Un retracto espera la devolución"
    return [Aviso(None, CORREO_DEL_EQUIPO, "", titulo, texto, PANEL), *_administracion(titulo, texto)]


CONSTRUCTORES = {
    "RECLAMO_ABIERTO": _abierto,
    "CANCELACION_ACEPTADA": _cancelacion,
    "RESPUESTA_DEL_ARTISTA": _respuesta,
    "DIRECCION_DE_DEVOLUCION": _direccion,
    "DEVOLUCION_RECIBIDA": _devolucion_recibida,
    "RECLAMO_RESUELTO": _resuelto,
    "CUENTA_PARA_REEMBOLSO": _pedir_cuenta,
    "REEMBOLSO_HECHO": _reembolso,
    "RETRACTO_SIN_DEVOLUCION": _retracto_sin_devolucion,
}
TIPOS = tuple(CONSTRUCTORES)
