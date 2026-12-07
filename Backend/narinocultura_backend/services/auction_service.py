from __future__ import annotations

import logging
from datetime import timedelta
from decimal import ROUND_CEILING, Decimal

from asgiref.sync import async_to_sync
from channels.layers import get_channel_layer
from django.conf import settings
from django.db import transaction
from django.db.models import F, Q
from django.utils import timezone

from apps.artworks.models import Artwork
from apps.auctions.models import Auction, Bid
from apps.marketplace.models import Order, OrderItem
from apps.users.models import UNPAID_AUCTION_WINS_LIMIT, User
from services import datos_para_vender, pilot_purchase
from services.notification_service import NotificationService
from utils.media import public_name
from utils.money import format_price

logger = logging.getLogger(__name__)

# HU-26: una subasta dura entre 1 y 30 días (la web y la app ofrecen 1, 3, 7, 14 o 30)
DURACION_MINIMA = timedelta(days=1)
DURACION_MAXIMA = timedelta(days=30)
DURACION_FUERA_DE_RANGO = "La subasta debe durar entre 1 y 30 días."


def revisar_duracion(starts_at, ends_at) -> None:
    """El fin va después del inicio y la subasta dura entre DURACION_MINIMA y DURACION_MAXIMA."""
    if ends_at <= starts_at:
        raise ValueError("La fecha fin debe ser mayor que la fecha inicio.")
    if not DURACION_MINIMA <= ends_at - starts_at <= DURACION_MAXIMA:
        raise ValueError(DURACION_FUERA_DE_RANGO)


BIDS_BLOCKED_MESSAGE = (
    "No puedes pujar: tienes dos subastas ganadas sin pagar. Escribe al equipo de Nariño Cultura para habilitarte."
)
# Recordatorios de pago (#508): el campo de la orden que marca el envío y cuánto falta para el plazo
REMINDERS = (
    ("reminder_2h_sent_at", timedelta(hours=2), 2),
    ("reminder_24h_sent_at", timedelta(hours=24), 24),
)


class BidsBlockedError(ValueError):
    """La cuenta tiene las pujas bloqueadas por subastas ganadas sin pagar: la API responde 403."""

    def __init__(self):
        super().__init__(BIDS_BLOCKED_MESSAGE)


class AuctionService:
    @staticmethod
    @transaction.atomic
    def create_auction(*, seller, artwork, base_price, starts_at, ends_at) -> Auction:
        if getattr(seller, "role", None) != "ARTISTA":
            raise ValueError("Solo un usuario ARTISTA puede crear subastas.")
        if artwork.artist.user_id != seller.id:
            raise ValueError("Solo puedes subastar tus propias obras.")
        if artwork.status != Artwork.Status.DISPONIBLE:
            raise ValueError("La obra debe estar DISPONIBLE para iniciar una subasta.")
        revisar_duracion(starts_at, ends_at)
        # V-0037: quien gana paga con el envío, y al artista hay que transferirle
        datos_para_vender.exigir(artwork.artist, de_prueba=artwork.is_pilot_test)

        auction = Auction.objects.create(
            artwork=artwork,
            seller=seller,
            base_price=base_price,
            current_price=base_price,
            starts_at=starts_at,
            ends_at=ends_at,
            status=Auction.Status.PENDIENTE,
        )
        NotificationService.send("AUCTION_PENDING", {
            "auction_id": str(auction.id),
            "artwork_title": artwork.title,
            "seller_email": seller.email,
            "seller_name": f"{seller.first_name} {seller.last_name}".strip() or seller.email,
        }, user=seller)
        return auction

    @staticmethod
    @transaction.atomic
    def approve_auction(*, auction: Auction, actor) -> Auction:
        if getattr(actor, "role", None) != "ADMINISTRADOR":
            raise ValueError("Solo un administrador puede aprobar subastas.")
        locked = Auction.objects.select_for_update().select_related("artwork", "seller").get(id=auction.id)
        if locked.status != Auction.Status.PENDIENTE:
            raise ValueError("Solo se pueden aprobar subastas en estado PENDIENTE.")
        if locked.ends_at <= timezone.now():
            raise ValueError("La subasta ya venció: su fecha de cierre pasó y no se puede aprobar.")
        # select_related("artwork") deja la obra bloqueada junto a la subasta (FOR UPDATE sobre el join interno):
        # una compra directa que la reserve a la vez espera a que esta aprobación termine
        if locked.artwork.status != Artwork.Status.DISPONIBLE:
            raise ValueError(
                "La obra ya no está disponible: no se puede aprobar la subasta. Recházala para avisar al vendedor."
            )
        locked.status = Auction.Status.ACTIVA
        locked.save(update_fields=["status", "updated_at"])
        locked.artwork.status = Artwork.Status.EN_SUBASTA
        locked.artwork.save(update_fields=["status", "updated_at"])
        NotificationService.send("AUCTION_OPENED", {
            "auction_id": str(locked.id),
            "artwork_title": locked.artwork.title,
            "seller_email": locked.seller.email,
            "seller_name": f"{locked.seller.first_name} {locked.seller.last_name}".strip() or locked.seller.email,
            "ends_at": locked.ends_at.isoformat(),
        }, user=actor)
        return locked

    @staticmethod
    @transaction.atomic
    def reject_auction(*, auction: Auction, actor) -> Auction:
        if getattr(actor, "role", None) != "ADMINISTRADOR":
            raise ValueError("Solo un administrador puede rechazar subastas.")
        locked = Auction.objects.select_for_update().select_related("artwork", "seller").get(id=auction.id)
        if locked.status != Auction.Status.PENDIENTE:
            raise ValueError("Solo se pueden rechazar subastas en estado PENDIENTE.")
        locked.status = Auction.Status.CANCELADA
        locked.save(update_fields=["status", "updated_at"])
        NotificationService.send("AUCTION_REJECTED", {
            "auction_id": str(locked.id),
            "artwork_title": locked.artwork.title,
            "seller_email": locked.seller.email,
            "seller_name": f"{locked.seller.first_name} {locked.seller.last_name}".strip() or locked.seller.email,
        }, user=actor)
        return locked

    @staticmethod
    def minimum_bid(auction: Auction) -> Decimal:
        """La puja más baja que se acepta ahora (HU-27): el precio actual (el base, si nadie ha pujado) más
        `AUCTION_MIN_INCREMENT_PCT`, redondeado hacia arriba al peso, y siempre al menos un peso más."""
        precio = auction.current_price
        subida = precio * (Decimal(100) + settings.AUCTION_MIN_INCREMENT_PCT) / Decimal(100)
        return max(subida.quantize(Decimal(1), rounding=ROUND_CEILING), precio.quantize(Decimal(1)) + 1)

    @staticmethod
    def place_bid(*, auction: Auction, bidder, amount: Decimal) -> Bid:
        if not bidder.is_authenticated:
            raise ValueError("Autenticación requerida.")

        with transaction.atomic():
            # Todas las validaciones se hacen sobre la fila bloqueada, para que dos pujas
            # simultáneas no vean un estado o un precio desactualizado.
            locked = Auction.objects.select_for_update().get(id=auction.id)
            if locked.seller_id == bidder.id:
                raise ValueError("No puedes pujar en tu propia subasta.")
            pilot_purchase.revisar_puja(bidder, locked)
            # Se lee de la base, no del usuario de la petición: el bloqueo pudo llegar mientras tanto
            if User.objects.filter(id=bidder.id, unpaid_auction_wins__gte=UNPAID_AUCTION_WINS_LIMIT).exists():
                raise BidsBlockedError()
            if locked.status != Auction.Status.ACTIVA:
                raise ValueError("La subasta no está activa.")

            now = timezone.now()
            if now < locked.starts_at:
                raise ValueError("La subasta aún no ha iniciado.")
            expired = now >= locked.ends_at
            if not expired:
                # Quien va ganando puede subir su propia puja (no se avisa a sí mismo); también con el incremento
                minima = AuctionService.minimum_bid(locked)
                if amount < minima:
                    raise ValueError(f"La puja mínima es {format_price(minima)}.")

                previous_bidder_id = locked.highest_bidder_id
                bid = Bid.objects.create(auction=locked, bidder=bidder, amount=amount)
                locked.current_price = amount
                locked.highest_bidder = bidder
                locked.save(update_fields=["current_price", "highest_bidder", "updated_at"])

                AuctionService._broadcast_on_commit(
                    auction_id=str(locked.id),
                    payload={
                        "type": "bid_placed",
                        "auction_id": str(locked.id),
                        "amount": str(amount),
                        "current_price": str(locked.current_price),
                        "highest_bidder_id": str(bidder.id),
                        "minimum_bid": str(AuctionService.minimum_bid(locked)),
                        "bidder_id": str(bidder.id),
                        "bidder_name": public_name(bidder),
                        "ends_at": locked.ends_at.isoformat(),
                    },
                )
                NotificationService.send(
                    "AUCTION_BID",
                    {
                        "auction_id": str(locked.id),
                        "amount": str(amount),
                        "bidder_id": str(bidder.id),
                        "previous_bidder_id": str(previous_bidder_id) if previous_bidder_id else None,
                    },
                    user=bidder,
                )
                return bid

        # El cierre se hace fuera de la transacción de la puja: si se hiciera dentro,
        # el ValueError lo revertiría.
        AuctionService._close_if_ended(auction_id=auction.id)
        raise ValueError("La subasta ya finalizó.")

    @staticmethod
    @transaction.atomic
    def close_auction(*, auction: Auction, actor) -> Auction:
        locked = Auction.objects.select_for_update().select_related("artwork").get(id=auction.id)
        if locked.status != Auction.Status.ACTIVA:
            raise ValueError("La subasta ya fue cerrada o cancelada.")
        if actor.id != locked.seller_id and getattr(actor, "role", None) != "ADMINISTRADOR":
            raise ValueError("No tienes permisos para cerrar esta subasta.")
        AuctionService._finalize(locked, actor=actor)
        return locked

    @staticmethod
    @transaction.atomic
    def _close_if_ended(*, auction_id) -> None:
        locked = Auction.objects.select_for_update().select_related("artwork").filter(id=auction_id).first()
        if not locked or locked.status != Auction.Status.ACTIVA:
            return
        if timezone.now() < locked.ends_at:
            return
        AuctionService._finalize(locked, actor=None)

    @staticmethod
    def _finalize(locked: Auction, *, actor) -> None:
        """Cierra una subasta ACTIVA ya bloqueada: fija el ganador, libera o reserva la obra,
        avisa a los clientes conectados y notifica. Lo usan el cierre manual y el automático."""
        artwork = locked.artwork
        if artwork.status != Artwork.Status.EN_SUBASTA:
            AuctionService._cancel_orphaned(locked, actor=actor)
            return
        locked.status = Auction.Status.CERRADA
        # Gana la puja más alta de una cuenta elegible: si la más alta es de una cuenta que quedó bloqueada o inactiva
        # mientras la subasta seguía abierta, gana la siguiente, con su monto
        winning_bid = AuctionService._eligible_bids(locked).first()
        locked.winner_id = winning_bid.bidder_id if winning_bid else None
        if winning_bid is not None and winning_bid.bidder_id != locked.highest_bidder_id:
            locked.highest_bidder_id = winning_bid.bidder_id
            locked.current_price = winning_bid.amount
        order = AuctionService._create_winner_order(locked) if locked.winner_id else None
        locked.payment_order = order
        locked.save(update_fields=["status", "winner", "highest_bidder", "current_price", "payment_order", "updated_at"])

        # Con ganador, la obra queda reservada (INACTIVA) hasta que pague o venza el plazo
        artwork.status = Artwork.Status.INACTIVA if locked.winner_id else Artwork.Status.DISPONIBLE
        artwork.save(update_fields=["status", "updated_at"])

        winner_id = str(locked.winner_id) if locked.winner_id else None
        AuctionService._broadcast_on_commit(
            auction_id=str(locked.id),
            payload={
                "type": "auction_closed",
                "auction_id": str(locked.id),
                "winner_id": winner_id,
                "current_price": str(locked.current_price),
                "ends_at": locked.ends_at.isoformat(),
            },
        )

        winner = locked.winner if locked.winner_id else None
        NotificationService.send("AUCTION_CLOSED", {
            "auction_id": str(locked.id),
            "artwork_title": artwork.title,
            "winner_id": winner_id,
            "winner_email": winner.email if winner else "",
            "winner_name": (f"{winner.first_name} {winner.last_name}".strip() or winner.email) if winner else "",
            "final_price": str(locked.current_price),
            "order_id": str(order.id) if order else None,
            "payment_due_at": order.payment_due_at.isoformat() if order else None,
        }, user=actor)

    @staticmethod
    def _cancel_orphaned(locked: Auction, *, actor) -> None:
        """La obra ya no está EN_SUBASTA (se vendió o cambió de estado por otra vía): no hay nada que adjudicar.
        La subasta se cancela sin ganador ni orden y no se toca la obra: reservarla o liberarla pisaría su estado real."""
        logger.warning(
            "Subasta %s cerrada sin adjudicar: la obra %s está en estado %s y no EN_SUBASTA.",
            locked.id, locked.artwork_id, locked.artwork.status,
        )
        locked.status = Auction.Status.CANCELADA
        locked.winner_id = None
        locked.save(update_fields=["status", "winner", "updated_at"])
        AuctionService._broadcast_on_commit(
            auction_id=str(locked.id),
            payload={
                "type": "auction_closed",
                "auction_id": str(locked.id),
                "winner_id": None,
                "status": Auction.Status.CANCELADA,
                "current_price": str(locked.current_price),
                "ends_at": locked.ends_at.isoformat(),
            },
        )

    @staticmethod
    def _create_winner_order(locked: Auction) -> Order:
        return AuctionService._create_order(locked, buyer_id=locked.winner_id, amount=locked.current_price)

    @staticmethod
    def _create_order(locked: Auction, *, buyer_id, amount: Decimal) -> Order:
        due = timezone.now() + timedelta(hours=settings.AUCTION_PAYMENT_HOURS)
        order = Order.objects.create(
            buyer_id=buyer_id,
            total_amount=amount,
            status=Order.Status.PENDIENTE,
            order_type=Order.Type.SUBASTA,
            payment_due_at=due,
            is_pilot_test=locked.artwork.is_pilot_test,
        )
        OrderItem.objects.create(order=order, artwork=locked.artwork, price=amount)
        return order

    @staticmethod
    def send_payment_reminders() -> int:
        """Recuerda pagar la orden de subasta 24 h y 2 h antes del plazo, una sola vez cada recordatorio.

        Primero va el de 2 h: si la tarea no corrió a tiempo y ya faltan menos de 2 h, se manda solo ese y el de 24 h
        se da por enviado. Una orden ya pagada o cancelada no recibe nada."""
        now = timezone.now()
        sent = 0
        for field, window, hours in REMINDERS:
            pending = Order.objects.filter(
                order_type=Order.Type.SUBASTA,
                status=Order.Status.PENDIENTE,
                payment_due_at__gt=now,
                payment_due_at__lte=now + window,
                **{f"{field}__isnull": True},
            )
            for order_id in list(pending.values_list("id", flat=True)):
                with transaction.atomic():
                    # Se vuelve a leer con bloqueo: el webhook pudo pagarla, o una corrida simultánea avisar ya
                    order = (
                        Order.objects.select_for_update()
                        .filter(id=order_id, status=Order.Status.PENDIENTE, **{f"{field}__isnull": True})
                        .first()
                    )
                    if not order:
                        continue
                    fields = [field]
                    setattr(order, field, now)
                    if order.reminder_24h_sent_at is None:
                        order.reminder_24h_sent_at = now
                        fields.append("reminder_24h_sent_at")
                    order.save(update_fields=[*fields, "updated_at"])
                    NotificationService.send(
                        "AUCTION_PAYMENT_REMINDER",
                        {
                            "order_id": str(order.id),
                            "buyer_email": order.buyer_email,
                            "total_amount": str(order.total_amount),
                            "payment_due_at": order.payment_due_at.isoformat(),
                            "hours_left": hours,
                        },
                        user=order.buyer,
                    )
                    sent += 1
        return sent

    @staticmethod
    def expire_unpaid_orders() -> int:
        """Cancela las órdenes de subasta cuyo plazo de pago venció.

        - **Orden del ganador:** cuenta el incumplimiento (a la segunda, se bloquean sus pujas), ofrece la obra una sola
          vez al segundo mejor postor y le avisa al artista. Si no hay segundo, la obra vuelve al catálogo.
        - **Orden del segundo postor:** la oferta termina, la obra vuelve al catálogo y se le avisa al artista.

        Como en la compra directa, no toca una orden con un pago ya iniciado en Wompi (transacción PENDIENTE con id de
        Wompi, p. ej. un PSE en curso): ese pago se resuelve con el webhook."""
        expired_ids = list(
            Order.objects.filter(
                order_type=Order.Type.SUBASTA,
                status=Order.Status.PENDIENTE,
                payment_due_at__lte=timezone.now(),
            ).values_list("id", flat=True)
        )
        expired = 0
        for order_id in expired_ids:
            with transaction.atomic():
                # Se vuelve a leer con bloqueo: el webhook de pago pudo confirmarla mientras tanto
                order = Order.objects.select_for_update().filter(id=order_id, status=Order.Status.PENDIENTE).first()
                if not order or AuctionService._payment_in_progress(order):
                    continue
                order.status = Order.Status.CANCELADO
                order.save(update_fields=["status", "updated_at"])
                auction = (
                    Auction.objects.select_for_update()
                    .filter(Q(payment_order=order) | Q(second_offer_order=order))
                    .first()
                )
                if auction is not None and auction.second_offer_order_id == order.id:
                    AuctionService.end_second_offer(auction, order, Auction.SecondOfferStatus.VENCIDA)
                else:
                    AuctionService._expire_winner_order(auction, order)
                expired += 1
        return expired

    @staticmethod
    def _payment_in_progress(order: Order) -> bool:
        from apps.payments.models import Transaction

        return (
            Transaction.objects.filter(order=order, status=Transaction.Status.PENDIENTE)
            .exclude(wompi_transaction_id="")
            .exists()
        )

    @staticmethod
    def _expire_winner_order(auction: Auction | None, order: Order) -> None:
        NotificationService.send(
            "AUCTION_PAYMENT_EXPIRED",
            {
                "order_id": str(order.id),
                "buyer_email": order.buyer_email,
                "total_amount": str(order.total_amount),
            },
            user=order.buyer,
        )
        if order.buyer_id is not None:
            AuctionService._count_unpaid_win(order.buyer_id)
        # Solo se ofrece una obra que sigue reservada para esta subasta: si cambió de estado por otra vía, no se toca
        reserved = auction is not None and auction.artwork.status == Artwork.Status.INACTIVA
        second_bid = AuctionService._second_best_bid(auction) if reserved else None
        if second_bid is None:
            AuctionService._release_artworks(order)
            if auction is not None:
                AuctionService._notify_artist(auction, order, outcome="CATALOGO")
            return
        offer = AuctionService._create_order(auction, buyer_id=second_bid.bidder_id, amount=second_bid.amount)
        auction.second_offer_to_id = second_bid.bidder_id
        auction.second_offer_order = offer
        auction.second_offer_status = Auction.SecondOfferStatus.OFRECIDA
        auction.save(update_fields=["second_offer_to", "second_offer_order", "second_offer_status", "updated_at"])
        NotificationService.send(
            "AUCTION_SECOND_OFFER",
            {
                "auction_id": str(auction.id),
                "order_id": str(offer.id),
                "artwork_title": auction.artwork.title,
                "buyer_email": offer.buyer_email,
                "total_amount": str(offer.total_amount),
                "payment_due_at": offer.payment_due_at.isoformat(),
            },
            user=offer.buyer,
        )
        AuctionService._notify_artist(auction, order, outcome="SEGUNDO_POSTOR")

    @staticmethod
    def handle_declined_payment(auction: Auction, order: Order) -> None:
        """Wompi rechazó el pago de la orden de una subasta (del ganador o de la oferta al segundo postor), que ya quedó
        CANCELADO. La orden y la subasta llegan bloqueadas, en el mismo orden que en el vencimiento.

        - **Antes del plazo** no se pierde nada: Wompi no deja reutilizar la referencia, así que se crea una orden de
          reemplazo para la misma persona, por el mismo monto, con el mismo plazo, los recordatorios ya enviados y la
          entrega que eligió (V-0037). La obra sigue reservada y se le avisa que puede intentarlo de nuevo.
        - **Después del plazo** sigue el camino del vencimiento: incumplimiento, segundo postor y aviso al artista."""
        is_offer = auction.second_offer_order_id == order.id
        if auction.artwork.status != Artwork.Status.INACTIVA:
            # La obra ya no está reservada para esta subasta (cambió por otra vía): no hay nada que reintentar ni liberar
            return
        if timezone.now() >= order.payment_due_at:
            if is_offer:
                AuctionService.end_second_offer(auction, order, Auction.SecondOfferStatus.VENCIDA)
            else:
                AuctionService._expire_winner_order(auction, order)
            return
        replacement = Order.objects.create(
            buyer_id=order.buyer_id,
            total_amount=order.total_amount,
            status=Order.Status.PENDIENTE,
            order_type=Order.Type.SUBASTA,
            payment_due_at=order.payment_due_at,
            reminder_24h_sent_at=order.reminder_24h_sent_at,
            reminder_2h_sent_at=order.reminder_2h_sent_at,
            is_pilot_test=order.is_pilot_test,
        )
        # V-0037: el total ya trae el envío; la obra va por la puja y la entrega elegida pasa igual a la orden nueva
        puja = order.items.values_list("price", flat=True).first()
        OrderItem.objects.create(order=replacement, artwork=auction.artwork, price=puja)
        for envio in order.shipments.all():
            envio.pk = None
            envio._state.adding = True
            envio.order = replacement
            envio.save()
        if is_offer:
            auction.second_offer_order = replacement
            auction.save(update_fields=["second_offer_order", "updated_at"])
        else:
            auction.payment_order = replacement
            auction.save(update_fields=["payment_order", "updated_at"])
        NotificationService.send(
            "AUCTION_PAYMENT_DECLINED",
            {
                "auction_id": str(auction.id),
                "order_id": str(replacement.id),
                "artwork_title": auction.artwork.title,
                "buyer_email": replacement.buyer_email,
                "total_amount": str(replacement.total_amount),
                "payment_due_at": replacement.payment_due_at.isoformat(),
            },
            user=replacement.buyer,
        )

    @staticmethod
    def _count_unpaid_win(user_id) -> None:
        """Suma un incumplimiento; si con este la cuenta llega al límite, le avisa que sus pujas quedaron bloqueadas."""
        User.objects.filter(id=user_id).update(unpaid_auction_wins=F("unpaid_auction_wins") + 1)
        user = User.objects.get(id=user_id)
        if user.unpaid_auction_wins == UNPAID_AUCTION_WINS_LIMIT:
            NotificationService.send("BIDS_BLOCKED", {"user_id": str(user.id), "user_email": user.email}, user=user)

    @staticmethod
    def _eligible_bids(auction: Auction):
        """Pujas de cuentas que pueden comprar: ni el vendedor, ni una cuenta inactiva o con las pujas bloqueadas.
        De la más alta a la más baja; a igual monto, la primera."""
        return (
            Bid.objects.filter(auction=auction, bidder__is_active=True)
            .exclude(bidder_id=auction.seller_id)
            .exclude(bidder__unpaid_auction_wins__gte=UNPAID_AUCTION_WINS_LIMIT)
            .order_by("-amount", "created_at")
        )

    @staticmethod
    def _second_best_bid(auction: Auction) -> Bid | None:
        """La puja elegible más alta de otra persona que no es el ganador. Es la más alta de esa persona, así que la
        orden va por el monto de su propia puja."""
        return AuctionService._eligible_bids(auction).exclude(bidder_id=auction.winner_id).first()

    @staticmethod
    def _release_artworks(order: Order) -> None:
        for item in order.items.select_related("artwork").exclude(artwork=None):
            if item.artwork.status == Artwork.Status.INACTIVA:
                item.artwork.status = Artwork.Status.DISPONIBLE
                item.artwork.save(update_fields=["status", "updated_at"])

    @staticmethod
    def end_second_offer(auction: Auction, order: Order, status: str) -> None:
        """La oferta al segundo postor termina sin venta (rechazada o vencida): la obra vuelve al catálogo y se le
        avisa al artista. No cuenta como incumplimiento: era una oferta. Solo se ofrece una vez."""
        auction.second_offer_status = status
        auction.save(update_fields=["second_offer_status", "updated_at"])
        AuctionService._release_artworks(order)
        AuctionService._notify_artist(auction, order, outcome="CATALOGO")

    @staticmethod
    def _notify_artist(auction: Auction, order: Order, *, outcome: str) -> None:
        """Al artista: quién no pagó (el ganador o el segundo postor) y qué pasó con la obra."""
        artist = auction.seller
        NotificationService.send(
            "AUCTION_NOT_PAID",
            {
                "auction_id": str(auction.id),
                "order_id": str(order.id),
                "artwork_title": auction.artwork.title,
                "artist_id": str(artist.id),
                "artist_email": artist.email,
                "artist_name": public_name(artist),
                "by": "SEGUNDO_POSTOR" if auction.second_offer_order_id == order.id else "GANADOR",
                "second_offer_status": auction.second_offer_status,
                "outcome": outcome,
            },
        )

    @staticmethod
    def decline_second_offer(*, order_id, user) -> Order:
        """«No me interesa»: el segundo postor rechaza la oferta y la obra vuelve al catálogo."""
        with transaction.atomic():
            # Mismo orden de bloqueo que el webhook y el vencimiento: primero la orden, después la subasta
            order = Order.objects.select_for_update().filter(id=order_id).first()
            auction = (
                Auction.objects.select_for_update().select_related("artwork", "seller")
                .filter(second_offer_order=order).first()
                if order else None
            )
            if auction is None or order.buyer_id != user.id:
                raise LookupError("No tienes una oferta con esa orden.")
            if order.status != Order.Status.PENDIENTE or auction.second_offer_status != Auction.SecondOfferStatus.OFRECIDA:
                raise ValueError("Esta oferta ya no está vigente.")
            if AuctionService._payment_in_progress(order):
                raise ValueError("Tienes un pago en curso para esta orden: espera a que Wompi lo resuelva.")
            order.status = Order.Status.CANCELADO
            order.save(update_fields=["status", "updated_at"])
            AuctionService.end_second_offer(auction, order, Auction.SecondOfferStatus.RECHAZADA)
            return order

    @staticmethod
    def enable_bids(*, user: User) -> User:
        """«Habilitar pujas» del administrador: reinicia el conteo de subastas ganadas sin pagar."""
        User.objects.filter(id=user.id).update(unpaid_auction_wins=0)
        user.unpaid_auction_wins = 0
        return user

    @staticmethod
    def _broadcast_on_commit(*, auction_id: str, payload: dict) -> None:
        # Se emite solo si la transacción se confirma: los clientes nunca ven un precio revertido
        transaction.on_commit(lambda: AuctionService._broadcast(auction_id=auction_id, payload=payload))

    @staticmethod
    def _broadcast(*, auction_id: str, payload: dict) -> None:
        channel_layer = get_channel_layer()
        async_to_sync(channel_layer.group_send)(
            f"auction_{auction_id}",
            {"type": "auction_event", "payload": payload},
        )
