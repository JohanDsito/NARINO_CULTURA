"""Correos que genera cada tipo de notificación de negocio.

Reemplaza la lógica que antes vivía en el flujo "Business Events" de n8n. Un tipo sin
constructor (p. ej. AUCTION_BID u ORDER_CREATED) no envía correo: solo queda en el
registro de notificaciones de la plataforma."""
from __future__ import annotations

from dataclasses import dataclass, field

from django.conf import settings
from django.utils import formats, timezone
from django.utils.dateparse import parse_date, parse_datetime

from services.email_service import first_name
from services.notification_envios import TIPOS as TIPOS_DE_ENVIO
from services.notification_reclamos import TIPOS as TIPOS_DE_RECLAMO
from utils.money import format_price


@dataclass(frozen=True)
class NotificationEmail:
    to: str
    subject: str
    template: str
    context: dict = field(default_factory=dict)


def _frontend(path: str) -> str:
    return f"{settings.FRONTEND_URL.rstrip('/')}{path}"


def parse_date_value(value):
    return parse_datetime(value) if isinstance(value, str) else value


def format_date(value) -> str:
    """Fecha legible en español y en hora de Colombia: "15 de diciembre de 2026, 8:00 p.m."."""
    moment = parse_date_value(value)
    if not moment:
        return ""
    return formats.date_format(timezone.localtime(moment), r"j \d\e F \d\e Y, g:i a").lower()


def payment_rule() -> str:
    """La regla de pago de las subastas en una línea (#508): la sala y el aviso de ganador la dicen igual."""
    return (
        f"Si ganas, tienes {settings.AUCTION_PAYMENT_HOURS} horas para pagar. "
        "Si no pagas dos subastas ganadas, se bloquean tus pujas."
    )


def auction_not_paid_text(payload) -> str:
    """Lo que pasó con la obra de una subasta sin pagar, para el artista (bandeja y correo)."""
    title = payload.get("artwork_title", "")
    if payload.get("by") == "SEGUNDO_POSTOR":
        if payload.get("second_offer_status") == "RECHAZADA":
            return f"El segundo mejor postor no quiso «{title}». La obra volvió al catálogo."
        return f"El segundo mejor postor no pagó «{title}» a tiempo. La obra volvió al catálogo."
    if payload.get("outcome") == "SEGUNDO_POSTOR":
        return f"Quien ganó «{title}» no pagó a tiempo. Se la ofrecimos al segundo mejor postor."
    return f"Quien ganó «{title}» no pagó a tiempo. La obra volvió al catálogo."


def _auction_opened(payload, log):
    return NotificationEmail(
        to=payload.get("seller_email", ""),
        subject=f"¡Tu subasta fue aprobada! — {payload.get('artwork_title', '')}",
        template="emails/notifications/auction_opened.html",
        context={
            "name": first_name(payload.get("seller_name")),
            "artwork_title": payload.get("artwork_title"),
            "details": [("Obra", payload.get("artwork_title")), ("Cierra el", format_date(payload.get("ends_at")))],
            "auction_url": _frontend(f"/auctions/{payload.get('auction_id', '')}"),
        },
    )


def _auction_rejected(payload, log):
    return NotificationEmail(
        to=payload.get("seller_email", ""),
        subject=f"Subasta no aprobada — {payload.get('artwork_title', '')}",
        template="emails/notifications/auction_rejected.html",
        context={"name": first_name(payload.get("seller_name")), "artwork_title": payload.get("artwork_title")},
    )


def _auction_closed(payload, log):
    if not payload.get("winner_email"):
        return None
    final_price = format_price(payload.get("final_price"))
    payment_due = format_date(payload.get("payment_due_at"))
    return NotificationEmail(
        to=payload["winner_email"],
        subject=f"¡Ganaste la subasta! — {payload.get('artwork_title', '')}",
        template="emails/notifications/auction_won.html",
        context={
            "name": first_name(payload.get("winner_name")),
            "artwork_title": payload.get("artwork_title"),
            "final_price": final_price,
            "payment_due": payment_due,
            "details": [("Obra", payload.get("artwork_title")), ("Precio final", final_price), ("Paga antes del", payment_due)],
            "orders_url": _frontend("/orders"),
            "payment_rule": payment_rule(),
        },
    )


def _auction_payment_reminder(payload, log):
    user = log.user
    amount = format_price(payload.get("total_amount"))
    due = format_date(payload.get("payment_due_at"))
    return NotificationEmail(
        to=payload.get("buyer_email", ""),
        subject=f"Te quedan {payload.get('hours_left')} horas para pagar tu subasta",
        template="emails/notifications/auction_payment_reminder.html",
        context={
            "name": user.first_name if user else "",
            "hours_left": payload.get("hours_left"),
            "details": [("Valor de la orden", amount), ("Paga antes del", due)],
            "orders_url": _frontend("/orders"),
        },
    )


def _auction_payment_declined(payload, log):
    user = log.user
    due = format_date(payload.get("payment_due_at"))
    return NotificationEmail(
        to=payload.get("buyer_email", ""),
        subject=f"Tu pago fue rechazado — {payload.get('artwork_title', '')}",
        template="emails/notifications/auction_payment_declined.html",
        context={
            "name": user.first_name if user else "",
            "due": due,
            "details": [("Valor de la orden", format_price(payload.get("total_amount"))), ("Paga antes del", due)],
            "orders_url": _frontend("/orders"),
        },
    )


def _auction_second_offer(payload, log):
    user = log.user
    amount = format_price(payload.get("total_amount"))
    return NotificationEmail(
        to=payload.get("buyer_email", ""),
        subject=f"Te ofrecemos una obra — {payload.get('artwork_title', '')}",
        template="emails/notifications/auction_second_offer.html",
        context={
            "name": user.first_name if user else "",
            "artwork_title": payload.get("artwork_title"),
            "amount": amount,
            "hours": settings.AUCTION_PAYMENT_HOURS,
            "details": [
                ("Obra", payload.get("artwork_title")),
                ("Tu puja", amount),
                ("Paga antes del", format_date(payload.get("payment_due_at"))),
            ],
            "orders_url": _frontend("/orders"),
        },
    )


def _auction_not_paid(payload, log):
    return NotificationEmail(
        to=payload.get("artist_email", ""),
        subject=f"Tu subasta no se pagó — {payload.get('artwork_title', '')}",
        template="emails/notifications/auction_not_paid.html",
        context={
            "name": first_name(payload.get("artist_name")),
            "text": auction_not_paid_text(payload),
            "auction_url": _frontend(f"/auctions/{payload.get('auction_id', '')}"),
        },
    )


def _bids_blocked(payload, log):
    user = log.user
    return NotificationEmail(
        to=payload.get("user_email", ""),
        subject="Tus pujas están bloqueadas",
        template="emails/notifications/bids_blocked.html",
        context={"name": user.first_name if user else ""},
    )


def _auction_payment_expired(payload, log):
    user = log.user
    return NotificationEmail(
        to=payload.get("buyer_email", ""),
        subject="Venció el plazo de pago de tu subasta",
        template="emails/notifications/auction_payment_expired.html",
        context={
            "name": user.first_name if user else "",
            "details": [("Valor de la orden", format_price(payload.get("total_amount")))],
        },
    )


def _payment_webhook(payload, log):
    if payload.get("status") != "APROBADO":
        return None
    from apps.marketplace.models import Order

    order = Order.objects.select_related("buyer").prefetch_related("items").filter(id=payload.get("order_id")).first()
    if not order or not order.buyer_email:
        return None
    titles = ", ".join(item.artwork_title for item in order.items.all())
    amount = format_price(order.total_amount)
    return NotificationEmail(
        to=order.buyer_email,
        subject="Pago confirmado — Nariño Cultura",
        template="emails/notifications/payment_approved.html",
        context={
            "name": order.buyer.first_name if order.buyer else order.buyer_name,
            "amount": amount,
            "details": [("Obra", titles), ("Valor pagado", amount), ("Referencia", str(order.id)[:8].upper())],
            "orders_url": _frontend("/orders"),
        },
    )


def _event_registration(payload, log):
    return NotificationEmail(
        to=payload.get("user_email", ""),
        subject=f"Inscripción confirmada — {payload.get('event_title', '')}",
        template="emails/notifications/event_registration.html",
        context={
            "name": first_name(payload.get("user_name")),
            "event_title": payload.get("event_title"),
            "details": [("Evento", payload.get("event_title")), ("Fecha", format_date(payload.get("event_date"))),
                        ("Lugar", payload.get("event_location"))],
            "event_url": _frontend(f"/events/{payload.get('event_id', '')}"),
        },
    )


def _event_reminder(payload, log):
    return NotificationEmail(
        to=payload.get("user_email", ""),
        subject=f"Recordatorio: {payload.get('event_title', '')}",
        template="emails/notifications/event_reminder.html",
        context={
            "name": first_name(payload.get("user_name")),
            "event_title": payload.get("event_title"),
            "details": [("Evento", payload.get("event_title")), ("Fecha", format_date(payload.get("event_date"))),
                        ("Lugar", payload.get("event_location"))],
            "event_url": _frontend(f"/events/{payload.get('event_id', '')}"),
        },
    )


def _event_changed(payload, log):
    return NotificationEmail(
        to=payload.get("user_email", ""),
        subject=f"Cambió la fecha o el lugar: {payload.get('event_title', '')}",
        template="emails/notifications/event_changed.html",
        context={
            "name": first_name(payload.get("user_name")),
            "event_title": payload.get("event_title"),
            "details": [("Evento", payload.get("event_title")), ("Fecha", format_date(payload.get("event_date"))),
                        ("Lugar", payload.get("event_location"))],
            "event_url": _frontend(f"/events/{payload.get('event_id', '')}"),
        },
    )


def _event_cancelled(payload, log):
    return NotificationEmail(
        to=payload.get("user_email", ""),
        subject=f"Evento cancelado: {payload.get('event_title', '')}",
        template="emails/notifications/event_cancelled.html",
        context={
            "name": first_name(payload.get("user_name")),
            "event_title": payload.get("event_title"),
            "details": [("Evento", payload.get("event_title")), ("Fecha", format_date(payload.get("event_date"))),
                        ("Lugar", payload.get("event_location"))],
            "events_url": _frontend("/events"),
        },
    )


def _profile_reminder(payload, log):
    return NotificationEmail(
        to=payload.get("user_email", ""),
        subject="Mantén tu perfil al día en Nariño Cultura",
        template="emails/notifications/profile_reminder.html",
        context={
            "name": first_name(payload.get("user_name")),
            "artistic_name": payload.get("artistic_name"),
            "days": payload.get("days"),
            "profile_url": _frontend("/dashboard/profile"),
        },
    )


def _artwork_sold(payload, log):
    artworks = ", ".join(payload.get("artworks") or [])
    amount = format_price(payload.get("seller_amount"))
    return NotificationEmail(
        to=payload.get("artist_email", ""),
        subject="¡Vendiste una obra! — Nariño Cultura",
        template="emails/notifications/artwork_sold.html",
        context={
            "name": first_name(payload.get("artist_name")),
            "artworks": artworks,
            "details": [("Obra", artworks), ("Te corresponde", amount),
                        ("Referencia", str(payload.get("order_id", ""))[:8].upper())],
            "sales_url": _frontend("/dashboard/sales"),
        },
    )


def _payout_paid(payload, log):
    reference = str(payload.get("order_id", ""))[:8].upper()
    amount = format_price(payload.get("net_amount"))
    return NotificationEmail(
        to=payload.get("artist_email", ""),
        subject="Te pagamos una venta — Nariño Cultura",
        template="emails/notifications/payout_paid.html",
        context={
            "name": first_name(payload.get("artist_name")),
            "amount": amount,
            "details": [
                ("Valor transferido", amount),
                ("Fecha", formats.date_format(parse_date(payload.get("paid_at", "")), r"j \d\e F \d\e Y").lower()),
                ("Referencia de la transferencia", payload.get("transfer_reference", "")),
                ("Orden", reference),
            ],
            "payouts_url": _frontend("/dashboard/payouts"),
        },
    )


_BOTON_ENVIO = {
    "/orders": "Ver mi pedido",
    "/dashboard/sales": "Ver mis ventas",
    "/dashboard/payouts": "Ver mis pagos",
    "/admin/claims": "Ver los reclamos",
}


def _envio(tipo, modulo="notification_envios"):
    """V-0037: el correo de un paso de la entrega o de un reclamo va a la persona principal (el primer aviso de la
    lista de `notification_envios` o `notification_reclamos`)."""

    def construir(payload, log):
        from importlib import import_module

        lista = import_module(f"services.{modulo}").avisos(tipo, payload)
        if not lista:
            return None
        aviso = lista[0]
        return NotificationEmail(
            to=aviso.email,
            subject=f"{aviso.title} — Nariño Cultura",
            template="emails/notifications/shipment_update.html",
            context={
                "name": first_name(aviso.name),
                "title": aviso.title,
                "body": aviso.body,
                "details": aviso.details,
                "url": _frontend(aviso.url),
                "label": _BOTON_ENVIO[aviso.url],
            },
        )

    return construir


def _datos_para_vender(payload, log):
    """V-0037: el correo de «Completa tus datos para vender» (`manage.py avisar_datos_para_vender`). La bandeja ya
    trae el aviso desde la migración, así que este tipo no tiene constructor allí."""
    from services import datos_para_vender

    faltan = tuple(payload.get("missing", ()))
    titulo = "Completa tus datos para vender"
    cuerpo = (
        "Desde ahora, para vender hay que tener datos de pago y envíos. Completa "
        f"{datos_para_vender.texto_para_el_artista(faltan)} en tu perfil: mientras tanto, nadie puede pagar tus obras."
    )
    return NotificationEmail(
        to=payload.get("artist_email", ""),
        subject=f"{titulo} — Nariño Cultura",
        template="emails/notifications/shipment_update.html",
        context={
            "name": first_name(payload.get("artist_name")),
            "title": titulo,
            "body": cuerpo,
            "details": [("Obras a la venta", payload.get("for_sale_count", ""))],
            "url": _frontend(datos_para_vender.seccion_del_perfil(faltan)),
            "label": "Completar mis datos",
        },
    )


CORREO_DEL_EQUIPO = "narinocultura@gmail.com"


def _cuenta_suspendida(payload, log):
    """V-0037 (G): la administración suspendió la cuenta. Va solo por correo: la persona ya no puede entrar a ver la
    bandeja. Dice la razón que escribió el administrador y a dónde escribir."""
    return NotificationEmail(
        to=payload.get("user_email", ""),
        subject="Suspendimos tu cuenta de Nariño Cultura",
        template="emails/notifications/shipment_update.html",
        context={
            "name": first_name(payload.get("user_name")),
            "title": "Suspendimos tu cuenta",
            "body": (
                "La administración de Nariño Cultura suspendió tu cuenta, así que por ahora no puedes entrar. Abajo "
                f"está la razón. Si quieres aclararlo o crees que es un error, escríbenos a {CORREO_DEL_EQUIPO}."
            ),
            "details": [("Razón", payload.get("reason", ""))],
            "url": f"mailto:{CORREO_DEL_EQUIPO}",
            "label": "Escribir al equipo",
        },
    )


def _terminos_nuevos(payload, log):
    """V-0037 (G): el aviso del cambio de los Términos y de la privacidad a las cuentas que ya existían
    (`manage.py avisar_terminos_nuevos`, Decreto 1377 de 2013, art. 5)."""
    return NotificationEmail(
        to=payload.get("user_email", ""),
        subject="Actualizamos los Términos y la Política de privacidad — Nariño Cultura",
        template="emails/notifications/shipment_update.html",
        context={
            "name": first_name(payload.get("user_name")),
            "title": "Actualizamos los Términos y la Política de privacidad",
            "body": (
                "Nariño Cultura ahora trae la entrega de las compras (por transportadora o para recoger en persona) y "
                "los reclamos con «Tengo un problema». Por eso hay unos Términos y condiciones nuevos, que explican "
                "cómo funciona comprar y vender, y la Política de privacidad pasa a la versión 1.7, con los datos de "
                "entrega, los envíos y los reclamos. La próxima vez que entres te pediremos aceptarlos antes de "
                "comprar, pujar o vender. Puedes leerlos antes en estos enlaces."
            ),
            "details": [
                ("Términos y condiciones", _frontend("/terminos")),
                ("Política de privacidad", _frontend("/privacidad")),
            ],
            "url": _frontend("/terminos"),
            "label": "Leer los Términos",
        },
    )


BUILDERS = {
    "AUCTION_OPENED": _auction_opened,
    "AUCTION_REJECTED": _auction_rejected,
    "AUCTION_CLOSED": _auction_closed,
    "AUCTION_PAYMENT_EXPIRED": _auction_payment_expired,
    "AUCTION_PAYMENT_REMINDER": _auction_payment_reminder,
    "AUCTION_PAYMENT_DECLINED": _auction_payment_declined,
    "AUCTION_SECOND_OFFER": _auction_second_offer,
    "AUCTION_NOT_PAID": _auction_not_paid,
    "BIDS_BLOCKED": _bids_blocked,
    "PAYMENT_WEBHOOK": _payment_webhook,
    "EVENT_REGISTRATION": _event_registration,
    "EVENT_REMINDER": _event_reminder,
    "EVENT_CHANGED": _event_changed,
    "EVENT_CANCELLED": _event_cancelled,
    "PROFILE_REMINDER": _profile_reminder,
    "ARTWORK_SOLD": _artwork_sold,
    "PAYOUT_PAID": _payout_paid,
    **{tipo: _envio(tipo) for tipo in TIPOS_DE_ENVIO},
    **{tipo: _envio(tipo, "notification_reclamos") for tipo in TIPOS_DE_RECLAMO},
    "DATOS_PARA_VENDER": _datos_para_vender,
    "CUENTA_SUSPENDIDA": _cuenta_suspendida,
    "TERMINOS_NUEVOS": _terminos_nuevos,
}


def build_notification_email(log) -> NotificationEmail | None:
    builder = BUILDERS.get(log.notification_type)
    email = builder(log.payload or {}, log) if builder else None
    if email is None or not email.to:
        return None
    return email
