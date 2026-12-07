"""Notificaciones de la bandeja de cada usuario (HU-B09).

Por cada evento de negocio decide quién debe enterarse dentro de la plataforma y con qué
texto. Los destinatarios se buscan en la base de datos: el `user` del NotificationLog es
quien provocó el evento, no necesariamente quien debe recibir el aviso."""
from __future__ import annotations

import logging
import uuid
from dataclasses import dataclass, field

from django.conf import settings
from django.contrib.auth import get_user_model
from django.db import transaction
from django.utils import formats, timezone

from services.notification_emails import auction_not_paid_text, parse_date_value, payment_rule
from utils.money import format_price

logger = logging.getLogger("services.notifications")


@dataclass(frozen=True)
class InboxItem:
    recipient_id: object
    title: str
    body: str
    data: dict = field(default_factory=dict)


def _when(value) -> str:
    moment = parse_date_value(value)
    if not moment:
        return ""
    return formats.date_format(timezone.localtime(moment), r"j \d\e F, g:i a").lower()


def _get(queryset, pk):
    """Busca por id; un id ausente o que no es UUID devuelve None en lugar de un error."""
    try:
        return queryset.filter(id=uuid.UUID(str(pk))).first()
    except (TypeError, ValueError):
        return None


def _auction(payload):
    from apps.auctions.models import Auction

    return _get(Auction.objects.select_related("artwork"), payload.get("auction_id"))


def _auction_data(auction) -> dict:
    return {"auction_id": str(auction.id), "url": f"/auctions/{auction.id}"}


def _follower_ids(artist):
    """Ids de quienes siguen al artista, sin él mismo."""
    from apps.artists.models import Follow

    return Follow.objects.filter(artist=artist).exclude(follower_id=artist.user_id).values_list("follower_id", flat=True)


def _artwork_data(artwork) -> dict:
    """Solo ids y datos públicos de la obra: nada de correos ni de datos de terceros."""
    return {"artwork_id": str(artwork.id), "url": f"/artworks/{artwork.id}"}


def _artwork(payload):
    from apps.artworks.models import Artwork

    return _get(Artwork.objects.select_related("artist"), payload.get("artwork_id"))


def _artwork_approved(payload):
    """Avisa a los seguidores del artista que una obra suya ya está publicada (una sola vez por obra)."""
    from apps.notifications.models import Notification

    artwork = _artwork(payload)
    # Una obra de prueba del piloto (V-0036) no se anuncia a nadie
    if not artwork or artwork.is_pilot_test:
        return []
    followers = list(_follower_ids(artwork.artist))
    already = set(
        Notification.objects.filter(
            notification_type="ARTWORK_APPROVED", data__artwork_id=str(artwork.id), recipient_id__in=followers
        ).values_list("recipient_id", flat=True)
    )
    data = _artwork_data(artwork)
    body = f"«{artwork.title}» ya está disponible en el catálogo."
    return [
        InboxItem(follower_id, "Nueva obra de un artista que sigues", body, data)
        for follower_id in followers
        if follower_id not in already
    ]


def _artwork_rejected(payload):
    """Avisa al artista que la moderación no aprobó su obra, con el motivo si lo hay."""
    artwork = _artwork(payload)
    if not artwork:
        return []
    reason = str(payload.get("reason") or "").strip()
    body = f"«{artwork.title}» no fue aprobada." + (f" Motivo: {reason}" if reason else "")
    data = {"artwork_id": str(artwork.id), "reason": reason, "url": "/dashboard/artworks"}
    return [InboxItem(artwork.artist.user_id, "Tu obra no fue aprobada", body, data)]


def _artwork_price_drop(payload):
    """Avisa a quienes tienen la obra en favoritos que bajó de precio."""
    from apps.marketplace.models import Favorite

    artwork = _artwork(payload)
    if not artwork:
        return []
    data = {**_artwork_data(artwork), "old_price": str(payload.get("old_price")), "new_price": str(payload.get("new_price"))}
    body = (
        f"«{artwork.title}» bajó de {format_price(payload.get('old_price'))} "
        f"a {format_price(payload.get('new_price'))}."
    )
    fans = Favorite.objects.filter(artwork=artwork).exclude(user_id=artwork.artist.user_id).values_list("user_id", flat=True)
    return [InboxItem(user_id, "Una obra de tus favoritos bajó de precio", body, data) for user_id in fans]


def _auction_pending(payload):
    title = payload.get("artwork_title", "una obra")
    admins = get_user_model().objects.filter(role="ADMINISTRADOR", is_active=True).values_list("id", flat=True)
    data = {"auction_id": payload.get("auction_id"), "url": "/admin/auctions"}
    return [
        InboxItem(admin_id, "Subasta pendiente de aprobación", f"«{title}» espera revisión para salir a subasta.", data)
        for admin_id in admins
    ]


def _auction_opened(payload):
    auction = _auction(payload)
    if not auction:
        return []
    ends = _when(payload.get("ends_at"))
    body = f"La subasta de «{auction.artwork.title}» ya está activa" + (f" hasta el {ends}." if ends else ".")
    items = [InboxItem(auction.seller_id, "Tu subasta fue aprobada", body, _auction_data(auction))]
    announcement = f"«{auction.artwork.title}» ya está en subasta" + (f" hasta el {ends}." if ends else ".")
    items += [
        InboxItem(follower_id, "Nueva subasta de un artista que sigues", announcement, _auction_data(auction))
        for follower_id in _follower_ids(auction.artwork.artist)
    ]
    return items


def _auction_rejected(payload):
    auction = _auction(payload)
    if not auction:
        return []
    body = f"La solicitud de subasta de «{auction.artwork.title}» no fue aprobada."
    return [InboxItem(auction.seller_id, "Subasta no aprobada", body, _auction_data(auction))]


def _auction_bid(payload):
    auction = _auction(payload)
    if not auction:
        return []
    title = auction.artwork.title
    amount = format_price(payload.get("amount"))
    items = [InboxItem(auction.seller_id, "Nueva puja en tu subasta", f"Ofrecieron {amount} por «{title}».", _auction_data(auction))]
    previous = payload.get("previous_bidder_id")
    if previous and previous != payload.get("bidder_id"):
        items.append(InboxItem(previous, "Te superaron en una subasta", f"Ahora la puja más alta por «{title}» es {amount}.", _auction_data(auction)))
    return items


def _auction_closed(payload):
    auction = _auction(payload)
    if not auction:
        return []
    title = auction.artwork.title
    price = format_price(payload.get("final_price"))
    data = _auction_data(auction)
    winner_id = payload.get("winner_id")
    if not winner_id:
        return [InboxItem(auction.seller_id, "Tu subasta cerró sin pujas", f"La obra «{title}» vuelve a estar disponible.", data)]

    due = _when(payload.get("payment_due_at"))
    winner_body = f"Ganaste «{title}» por {price}." + (f" Paga antes del {due}. {payment_rule()}" if due else "")
    winner_data = {**data, "order_id": payload.get("order_id"), "url": "/orders"} if payload.get("order_id") else data
    items = [
        InboxItem(winner_id, "¡Ganaste la subasta!", winner_body, winner_data),
        InboxItem(auction.seller_id, "Tu subasta cerró", f"«{title}» se adjudicó por {price}.", data),
    ]
    # Quienes pujaron y no ganaron: un solo aviso por persona, sin el ganador ni el vendedor
    losers = (
        auction.bids.exclude(bidder_id__in=[winner_id, auction.seller_id])
        .order_by().values_list("bidder_id", flat=True).distinct()
    )
    items += [
        InboxItem(bidder_id, "La subasta terminó", f"«{title}» se adjudicó a otra persona por {price}.", data)
        for bidder_id in losers
    ]
    return items


def _auction_payment_expired(payload):
    from apps.marketplace.models import Order

    order = _get(Order.objects, payload.get("order_id"))
    if not order:
        return []
    body = "La orden de la obra que ganaste en subasta se canceló porque venció el plazo de pago."
    return [InboxItem(order.buyer_id, "Venció el plazo de pago", body, {"order_id": str(order.id), "url": "/orders"})]


def _order_title(order) -> str:
    item = order.items.order_by("created_at").first()
    return item.artwork_title if item else ""


def _auction_payment_reminder(payload):
    from apps.marketplace.models import Order

    order = _get(Order.objects, payload.get("order_id"))
    if not order:
        return []
    body = (
        f"Te quedan {payload.get('hours_left')} horas para pagar «{_order_title(order)}» "
        f"({format_price(order.total_amount)}). Paga antes del {_when(order.payment_due_at)}."
    )
    return [InboxItem(order.buyer_id, "Recuerda pagar tu subasta", body, {"order_id": str(order.id), "url": "/orders"})]


def _auction_payment_declined(payload):
    from apps.marketplace.models import Order

    order = _get(Order.objects, payload.get("order_id"))
    if not order:
        return []
    body = f"Tu pago fue rechazado. Puedes intentarlo de nuevo antes del {_when(order.payment_due_at)}."
    return [InboxItem(order.buyer_id, "Pago rechazado", body, {"order_id": str(order.id), "url": "/orders"})]


def _auction_second_offer(payload):
    from apps.marketplace.models import Order

    order = _get(Order.objects, payload.get("order_id"))
    if not order:
        return []
    body = (
        f"Te ofrecemos la obra «{_order_title(order)}» por tu puja de {format_price(order.total_amount)}. "
        f"Tienes {settings.AUCTION_PAYMENT_HOURS} horas para pagar. Si no te interesa, puedes rechazarla."
    )
    return [InboxItem(order.buyer_id, "Te ofrecemos una obra", body, {"order_id": str(order.id), "url": "/orders"})]


def _auction_not_paid(payload):
    auction = _auction(payload)
    if not auction:
        return []
    return [InboxItem(auction.seller_id, "Tu subasta no se pagó", auction_not_paid_text(payload), _auction_data(auction))]


def _bids_blocked(payload):
    body = (
        "No pagaste dos subastas ganadas, así que no puedes pujar. "
        "Escribe al equipo de Nariño Cultura para habilitarte."
    )
    return [InboxItem(payload.get("user_id"), "Tus pujas están bloqueadas", body, {"url": "/auctions"})]


def _terminos_nuevos(payload):
    """V-0037 (G): el aviso del cambio de los Términos y de la privacidad (`manage.py avisar_terminos_nuevos`)."""
    body = (
        "Hay Términos y condiciones nuevos y la Política de privacidad pasa a la versión 1.7: suman la entrega de las "
        "compras y los reclamos. Léelos y acéptalos para seguir comprando, pujando y vendiendo."
    )
    return [InboxItem(payload.get("user_id"), "Actualizamos los términos y la política", body, {"url": "/terminos"})]


def _titles(titles) -> str:
    """«A», «B» y «C»."""
    quoted = [f"«{title}»" for title in titles]
    return quoted[0] if len(quoted) == 1 else f"{', '.join(quoted[:-1])} y {quoted[-1]}"


def _back_to_cart(payload) -> tuple[str, dict] | None:
    """Texto y enlace del aviso de una compra cancelada cuyas obras volvieron al carrito
    (`MarketplaceService.release_cancelled_order`). None si el evento no lo dice (eventos anteriores)."""
    if "returned_to_cart" not in payload:
        return None
    returned, unavailable = payload["returned_to_cart"], payload.get("unavailable") or []
    parts = []
    if returned:
        verb = "Volvió" if len(returned) == 1 else "Volvieron"
        parts.append(f"{verb} a tu carrito {_titles(returned)}: puedes pagar de nuevo cuando quieras.")
    if unavailable:
        state = "ya no está disponible" if len(unavailable) == 1 else "ya no están disponibles"
        parts.append(f"{_titles(unavailable)} {state}.")
    # Con obras en el carrito el aviso lleva a pagarlas; si no queda ninguna, al pedido
    data = {"url": "/checkout"} if returned else {"order_id": payload.get("order_id"), "url": "/orders"}
    return " ".join(parts), data


def _order_reservation_expired(payload):
    from apps.marketplace.models import Order

    order = _get(Order.objects, payload.get("order_id"))
    if not order:
        return []
    cart = _back_to_cart(payload)
    if cart:
        text, data = cart
        return [InboxItem(order.buyer_id, "Tu reserva venció", f"No se completó el pago a tiempo. {text}", data)]
    body = "No se completó el pago a tiempo y las obras de tu pedido volvieron al catálogo."
    return [InboxItem(order.buyer_id, "Tu reserva venció", body, {"order_id": str(order.id), "url": "/orders"})]


def _payment_amount_mismatch(payload):
    """Wompi aprobó un monto que no es el total de la orden (V-0037): la administración lo reembolsa y el comprador
    sabe que su pedido sigue por pagar."""
    from apps.marketplace.models import Order

    order = _get(Order.objects.all(), payload.get("order_id"))
    if not order:
        return []
    referencia = str(order.id)[:8].upper()
    cobro = format_price(payload.get("amount"))
    total = format_price(payload.get("order_total"))
    texto_admin = (
        f"Wompi aprobó {cobro} (transacción {payload.get('wompi_transaction_id') or 'sin id'}) para el pedido "
        f"{referencia}, que cuesta {total}. La orden no quedó pagada: reembolsa ese cobro."
    )
    admins = get_user_model().objects.filter(role="ADMINISTRADOR", is_active=True).values_list("id", flat=True)
    data_admin = {"order_id": str(order.id), "url": "/admin/transactions"}
    return [
        InboxItem(
            order.buyer_id,
            "Tu pago no coincide con tu pedido",
            f"Wompi te cobró {cobro}, pero tu pedido {referencia} cuesta {total}. "
            "Te devolvemos ese cobro y el pedido sigue por pagar.",
            {"order_id": str(order.id), "url": "/orders"},
        ),
        *(InboxItem(admin_id, "Un pago no coincide con su pedido", texto_admin, data_admin) for admin_id in admins),
    ]


def _payment_to_refund(payload):
    """Wompi aprobó un cobro que no paga el pedido (#S1): el pedido ya estaba pagado (cobro repetido) o ya no estaba
    por pagar. El pedido no cambia; la administración devuelve ese cobro y el comprador sabe qué pasa con su dinero."""
    from apps.marketplace.models import Order

    order = _get(Order.objects.all(), payload.get("order_id"))
    if not order:
        return []
    referencia = str(order.id)[:8].upper()
    cobro = format_price(payload.get("amount"))
    if payload.get("reason") == "REPETIDO":
        al_comprador = f"Tu pedido {referencia} ya estaba pagado y Wompi te cobró otra vez {cobro}. Te devolvemos ese cobro."
        motivo = "que ya estaba pagado"
    else:
        al_comprador = (
            f"Tu pago de {cobro} llegó cuando el pedido {referencia} ya no estaba por pagar. Te devolvemos ese cobro."
        )
        motivo = "que ya no estaba por pagar"
    texto_admin = (
        f"Wompi aprobó {cobro} (transacción {payload.get('wompi_transaction_id') or 'sin id'}) para el pedido "
        f"{referencia}, {motivo}. Devuelve ese cobro y regístralo en Transacciones."
    )
    admins = get_user_model().objects.filter(role="ADMINISTRADOR", is_active=True).values_list("id", flat=True)
    data_admin = {"order_id": str(order.id), "url": "/admin/transactions"}
    return [
        InboxItem(order.buyer_id, "Te devolvemos un cobro", al_comprador, {"order_id": str(order.id), "url": "/orders"}),
        *(InboxItem(admin_id, "Hay un cobro por devolver", texto_admin, data_admin) for admin_id in admins),
    ]


def _payment_refunded(payload):
    """La administración (o Wompi) devolvió un cobro que no pagó el pedido: el comprador lo sabe."""
    from apps.marketplace.models import Order

    order = _get(Order.objects.all(), payload.get("order_id"))
    if not order:
        return []
    referencia = str(order.id)[:8].upper()
    cobro = format_price(payload.get("amount"))
    return [
        InboxItem(
            order.buyer_id,
            "Te devolvimos un cobro",
            f"Devolvimos los {cobro} que Wompi te cobró por el pedido {referencia}. "
            "Según tu banco, puede tardar unos días en verse.",
            {"order_id": str(order.id), "url": "/orders"},
        )
    ]


def _payment_webhook(payload):
    from apps.marketplace.models import Order

    cart = _back_to_cart(payload) if payload.get("status") == "RECHAZADO" else None
    if payload.get("status") != "APROBADO" and not cart:
        return []
    order = _get(Order.objects.prefetch_related("items"), payload.get("order_id"))
    if not order:
        return []
    if cart:
        text, data = cart
        return [InboxItem(order.buyer_id, "Tu pago no se completó", text, data)]
    data = {"order_id": str(order.id), "url": "/orders"}
    items = [InboxItem(order.buyer_id, "Pago confirmado", f"Recibimos tu pago de {format_price(order.total_amount)}.", data)]
    # Un renglón sin vendedor (su cuenta ya se eliminó) no tiene a quién avisar
    for item in order.items.exclude(seller=None):
        items.append(
            InboxItem(
                item.seller_id,
                "¡Vendiste una obra!",
                f"«{item.artwork_title}» se vendió por {format_price(item.price)}.",
                {"url": "/dashboard/sales"},
            )
        )
    return items


def _event_registration(payload):
    from apps.events.models import Event

    event = _get(Event.objects, payload.get("event_id"))
    if not event:
        return []
    user_id = get_user_model().objects.filter(email=payload.get("user_email")).values_list("id", flat=True).first()
    if not user_id:
        return []
    when = _when(event.start_date)
    body = f"Te inscribiste en «{event.title}»" + (f", el {when}." if when else ".")
    return [InboxItem(user_id, "Inscripción confirmada", body, {"event_id": str(event.id), "url": f"/events/{event.id}"})]


def _event_reminder(payload):
    from apps.events.models import Event

    event = _get(Event.objects, payload.get("event_id"))
    if not event or not payload.get("user_id"):
        return []
    when = _when(event.start_date)
    body = f"«{event.title}» empieza" + (f" el {when}" if when else " pronto")
    body += f" en {event.location}." if event.location else "."
    data = {"event_id": str(event.id), "url": f"/events/{event.id}"}
    return [InboxItem(payload["user_id"], "Tu evento está por empezar", body, data)]


def _event_changed(payload):
    if not payload.get("user_id"):
        return []
    when = _when(payload.get("event_date"))
    body = f"«{payload.get('event_title', '')}» ahora es" + (f" el {when}" if when else " en otra fecha")
    body += f" en {payload['event_location']}." if payload.get("event_location") else "."
    data = {"event_id": payload.get("event_id", ""), "url": f"/events/{payload.get('event_id', '')}"}
    return [InboxItem(payload["user_id"], "Tu evento cambió", body, data)]


def _event_cancelled(payload):
    if not payload.get("user_id"):
        return []
    when = _when(payload.get("event_date"))
    body = f"«{payload.get('event_title', '')}»" + (f", que era el {when}," if when else "")
    body += " se canceló. Tu inscripción quedó sin efecto."
    # El evento ya no existe: el aviso no lleva a ninguna parte
    return [InboxItem(payload["user_id"], "Se canceló un evento", body, {})]


def _profile_reminder(payload):
    if not payload.get("user_id"):
        return []
    days = payload.get("days")
    body = f"Hace {days} días que tu perfil no tiene novedades. " if days else "Tu perfil no tiene novedades. "
    body += "Publica una obra o actualiza tu perfil para que más personas te encuentren."
    data = {"artist_id": payload.get("artist_id", ""), "url": "/dashboard/profile"}
    return [InboxItem(payload["user_id"], "Mantén tu perfil al día", body, data)]


def _event_published(payload):
    from apps.events.models import Event

    event = _get(Event.objects, payload.get("event_id"))
    if not event:
        return []
    data = {"event_id": str(event.id), "url": f"/events/{event.id}"}
    return [InboxItem(event.organizer_id, "Tu evento fue publicado", f"«{event.title}» ya aparece en la agenda cultural.", data)]


def _payout_paid(payload):
    from apps.payments.models import Payout

    payout = _get(Payout.objects, payload.get("payout_id"))
    if not payout:
        return []
    body = (
        f"Te transferimos {format_price(payout.net_amount)} por tu venta de la orden "
        f"{str(payout.order_id)[:8].upper()}. Referencia de la transferencia: {payout.transfer_reference}."
    )
    return [InboxItem(payout.artist_id, "Te pagamos una venta", body, {"url": "/dashboard/payouts"})]


def _envio(tipo, modulo="notification_envios"):
    """V-0037: los avisos de la entrega y de los reclamos salen de `notification_envios` y `notification_reclamos`,
    que comparten los textos con el correo."""

    def construir(payload):
        from importlib import import_module

        avisos = import_module(f"services.{modulo}").avisos
        return [
            InboxItem(a.user_id, a.title, a.body, {"url": a.url, "order_id": payload.get("order_id", "")})
            for a in avisos(tipo, payload)
        ]

    return construir


BUILDERS = {
    "ARTWORK_APPROVED": _artwork_approved,
    "ARTWORK_REJECTED": _artwork_rejected,
    "ARTWORK_PRICE_DROP": _artwork_price_drop,
    "AUCTION_PENDING": _auction_pending,
    "AUCTION_OPENED": _auction_opened,
    "AUCTION_REJECTED": _auction_rejected,
    "AUCTION_BID": _auction_bid,
    "AUCTION_CLOSED": _auction_closed,
    "AUCTION_PAYMENT_EXPIRED": _auction_payment_expired,
    "AUCTION_PAYMENT_REMINDER": _auction_payment_reminder,
    "AUCTION_PAYMENT_DECLINED": _auction_payment_declined,
    "AUCTION_SECOND_OFFER": _auction_second_offer,
    "AUCTION_NOT_PAID": _auction_not_paid,
    "BIDS_BLOCKED": _bids_blocked,
    "PAYMENT_WEBHOOK": _payment_webhook,
    "PAYMENT_AMOUNT_MISMATCH": _payment_amount_mismatch,
    "PAYMENT_TO_REFUND": _payment_to_refund,
    "PAYMENT_REFUNDED": _payment_refunded,
    "EVENT_REGISTRATION": _event_registration,
    "EVENT_REMINDER": _event_reminder,
    "EVENT_CHANGED": _event_changed,
    "EVENT_CANCELLED": _event_cancelled,
    "ORDER_RESERVATION_EXPIRED": _order_reservation_expired,
    "EVENT_PUBLISHED": _event_published,
    "PROFILE_REMINDER": _profile_reminder,
    "PAYOUT_PAID": _payout_paid,
    # V-0037: uno por línea, como los demás: la web y la app leen esta lista para conocer cada tipo
    "SHIPMENT_SHIPPED": _envio("SHIPMENT_SHIPPED"),
    "SHIPMENT_READY": _envio("SHIPMENT_READY"),
    "SHIPMENT_DELIVERED": _envio("SHIPMENT_DELIVERED"),
    "SHIPMENT_DISPATCH_REMINDER": _envio("SHIPMENT_DISPATCH_REMINDER"),
    "SHIPMENT_LATE": _envio("SHIPMENT_LATE"),
    "SHIPMENT_CONFIRM_REMINDER": _envio("SHIPMENT_CONFIRM_REMINDER"),
    "SHIPMENT_PICKUP_REMINDER": _envio("SHIPMENT_PICKUP_REMINDER"),
    "SHIPMENT_PICKUP_STALE": _envio("SHIPMENT_PICKUP_STALE"),
    # V-0037 (F): los reclamos
    "RECLAMO_ABIERTO": _envio("RECLAMO_ABIERTO", "notification_reclamos"),
    "CANCELACION_ACEPTADA": _envio("CANCELACION_ACEPTADA", "notification_reclamos"),
    "RESPUESTA_DEL_ARTISTA": _envio("RESPUESTA_DEL_ARTISTA", "notification_reclamos"),
    "DIRECCION_DE_DEVOLUCION": _envio("DIRECCION_DE_DEVOLUCION", "notification_reclamos"),
    "DEVOLUCION_RECIBIDA": _envio("DEVOLUCION_RECIBIDA", "notification_reclamos"),
    "RECLAMO_RESUELTO": _envio("RECLAMO_RESUELTO", "notification_reclamos"),
    "CUENTA_PARA_REEMBOLSO": _envio("CUENTA_PARA_REEMBOLSO", "notification_reclamos"),
    "REEMBOLSO_HECHO": _envio("REEMBOLSO_HECHO", "notification_reclamos"),
    "RETRACTO_SIN_DEVOLUCION": _envio("RETRACTO_SIN_DEVOLUCION", "notification_reclamos"),
    "PAYOUT_RELEASED": _envio("PAYOUT_RELEASED"),
    "TERMINOS_NUEVOS": _terminos_nuevos,
}

# Tipos que llegan a la bandeja sin un builder: los crea una migración, una sola vez. Las bandejas de la web y de la
# app también los conocen (V-0035: el aviso de que el contacto ahora se publica solo con el interruptor)
TIPOS_SIN_BUILDER = (
    "CONTACTO_PUBLICO",
    "DATOS_PARA_VENDER",
)


def build_inbox_items(notification_type: str, payload: dict) -> list[InboxItem]:
    builder = BUILDERS.get(notification_type)
    if not builder:
        return []
    try:
        # Savepoint: en PostgreSQL una consulta fallida invalidaría la transacción del llamador
        with transaction.atomic():
            items = builder(payload or {})
        # Un destinatario vacío es una cuenta eliminada (p. ej. el comprador de una orden conservada)
        return [item for item in items if item.recipient_id]
    except Exception:
        # La bandeja es secundaria: un dato inesperado no puede tumbar la puja o el pago
        logger.exception("No se pudo construir la notificación %s", notification_type)
        return []
