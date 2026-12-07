from __future__ import annotations

import hashlib
import hmac
import logging
import uuid
from decimal import Decimal

from django.conf import settings
from django.db import transaction
from django.db.models import Q
from django.utils import timezone

from apps.artworks.models import Artwork
from apps.auctions.models import Auction
from apps.marketplace.models import Order
from apps.payments.models import Transaction
from services import pilot_purchase, shipping_service
from services.auction_service import AuctionService
from services.marketplace_service import MarketplaceService
from services.notification_service import NotificationService
from services.payout_service import PayoutService

logger = logging.getLogger("apps.payments")

# Transiciones de la orden que puede provocar un evento de Wompi. Cualquier otra
# combinación (p. ej. un DECLINED que llega después de un APPROVED, o un evento
# duplicado) se registra en la transacción pero no modifica la orden.
ORDER_TRANSITIONS = {
    (Order.Status.PENDIENTE, Transaction.Status.APROBADO): Order.Status.PAGADO,
    (Order.Status.PENDIENTE, Transaction.Status.RECHAZADO): Order.Status.CANCELADO,
    (Order.Status.PAGADO, Transaction.Status.REEMBOLSADO): Order.Status.REEMBOLSADO,
}

# Eventos de Wompi que devuelven el dinero de un cobro ya aprobado
REFUND_EVENTS = {"VOIDED", "REFUNDED", "REVERSED"}

# Cobros aprobados que no pagaron la orden: se devuelven y nunca cambian la orden
COBROS_APARTE = {Transaction.Status.MONTO_DISTINTO, Transaction.Status.POR_REEMBOLSAR}

# Una transacción solo avanza: un evento que llega tarde (un DECLINED después del APPROVED, un APPROVED después del
# reembolso) no la devuelve a un estado anterior
SIGUIENTES = {
    Transaction.Status.APROBADO: {Transaction.Status.APROBADO, Transaction.Status.REEMBOLSADO},
    Transaction.Status.REEMBOLSADO: {Transaction.Status.REEMBOLSADO},
}


class PaymentService:
    @staticmethod
    @transaction.atomic
    def initiate_payment(*, user, order_id) -> dict:
        order = Order.objects.select_for_update().prefetch_related("items", "items__artwork").filter(id=order_id).first()
        if not order:
            raise ValueError("Orden no encontrada.")
        if getattr(user, "role", None) != "ADMINISTRADOR" and order.buyer_id != user.id:
            raise ValueError("No tienes permisos para pagar esta orden.")
        if order.status != Order.Status.PENDIENTE:
            raise ValueError("La orden no está en estado PENDIENTE.")
        if order.payment_due_at and order.payment_due_at <= timezone.now():
            raise ValueError("El plazo para pagar esta orden venció.")
        # V-0036: en el piloto solo se pagan obras de prueba, y una obra de prueba solo se paga en el piloto. Un renglón
        # sin obra (se borró) no cuenta: la orden ya quedó marcada al crearse
        pilot_purchase.revisar_compra(user, [i.artwork for i in order.items.all() if i.artwork is not None])
        # V-0037: sin la entrega elegida no se sabe cuánto cobrar ni a dónde enviar (la subasta ganada la elige antes)
        if not order.shipments.exists():
            raise ValueError("Elige cómo recibir tu obra antes de pagar.")

        # Reabrir el pago (recargar la página, volver a pulsar "Pagar") reutiliza el intento pendiente:
        # así no quedan transacciones PENDIENTE huérfanas junto a la aprobada.
        # Solo si es por el mismo total: la entrega de una subasta pudo cambiarlo (V-0037)
        tx = (
            Transaction.objects.filter(
                order=order, status=Transaction.Status.PENDIENTE, wompi_transaction_id="", amount=order.total_amount
            )
            .order_by("-created_at")
            .first()
        )
        if tx is None:
            tx = Transaction.objects.create(
                order=order, amount=order.total_amount, currency="COP", status=Transaction.Status.PENDIENTE
            )
        else:
            # Marca cuándo se abrió el pago por última vez: la entrega no cambia en un rato (set_order_delivery)
            tx.save(update_fields=["updated_at"])
        reference = str(order.id)
        amount_in_cents = PaymentService._amount_in_cents(order.total_amount)
        currency = "COP"
        signature = PaymentService._integrity_signature(reference=reference, amount_in_cents=amount_in_cents, currency=currency)

        NotificationService.send(
            "PAYMENT_INITIATED",
            {"order_id": reference, "transaction_id": str(tx.id), "amount_in_cents": amount_in_cents, "currency": currency},
            user=user,
        )
        return {
            "transaction_id": str(tx.id),
            "public_key": getattr(settings, "WOMPI_PUBLIC_KEY", ""),
            "reference": reference,
            "amount_in_cents": amount_in_cents,
            "currency": currency,
            "integrity_signature": signature,
            # La app pasa esta dirección como `redirect-url` de Wompi: es una página de la web que la app abre
            # (App Link) para volver al resultado del pago. Va en la ruta y no en la consulta porque Wompi le
            # agrega `?id=<transacción>` al volver.
            "redirect_url": f"{settings.FRONTEND_URL.rstrip('/')}/payment/pending/{reference}",
        }

    @staticmethod
    def _integrity_signature(*, reference: str, amount_in_cents: int, currency: str) -> str:
        key = getattr(settings, "WOMPI_INTEGRITY_KEY", "")
        raw = f"{reference}{amount_in_cents}{currency}{key}".encode()
        return hashlib.sha256(raw).hexdigest()

    @staticmethod
    def _amount_in_cents(amount) -> int:
        return int((Decimal(amount) * 100).quantize(Decimal("1")))

    @staticmethod
    def event_signature_string(*, payload: dict, secret: str) -> str | None:
        """Cadena que Wompi firma: valores de `signature.properties` (rutas dentro de `data`),
        en el orden recibido, seguidos de `timestamp` y del secreto de eventos."""
        signature = payload.get("signature") or {}
        properties = signature.get("properties")
        timestamp = payload.get("timestamp")
        if not isinstance(properties, list) or not properties or timestamp in (None, ""):
            return None

        values = []
        for prop in properties:
            value = payload.get("data") or {}
            for key in str(prop).split("."):
                if not isinstance(value, dict) or key not in value:
                    return None
                value = value[key]
            values.append(str(value))
        return "".join(values) + str(timestamp) + secret

    @staticmethod
    def is_valid_event_signature(*, payload: dict, header_checksum: str = "") -> bool:
        secret = getattr(settings, "WOMPI_EVENTS_SECRET", "")
        if not secret:
            logger.error("Wompi webhook rechazado: WOMPI_EVENTS_SECRET no está configurado.")
            return False

        received = (payload.get("signature") or {}).get("checksum") or header_checksum
        raw = PaymentService.event_signature_string(payload=payload, secret=secret)
        if not received or raw is None:
            return False
        expected = hashlib.sha256(raw.encode("utf-8")).hexdigest()
        return hmac.compare_digest(expected.upper(), str(received).upper())

    @staticmethod
    def _notify_artists_of_sale(order, payouts) -> None:
        """Un correo por artista con sus obras de la orden y lo que le corresponde: el neto de su liquidación, ya
        descontada la comisión de la plataforma (la bandeja ya lo avisa)."""
        net = {payout.artist_id: payout.net_amount for payout in payouts}
        by_artist = {}
        # Orden alfabético: el correo lista las obras siempre igual
        for item in order.items.exclude(seller=None).select_related("seller").order_by("artwork_title"):
            by_artist.setdefault(item.seller, []).append(item)
        for user, items in by_artist.items():
            NotificationService.send(
                "ARTWORK_SOLD",
                {
                    "order_id": str(order.id),
                    "artist_email": user.email,
                    "artist_name": f"{user.first_name} {user.last_name}".strip() or user.email,
                    "artworks": [item.artwork_title for item in items],
                    "seller_amount": str(net[user.id]),
                },
                user=user,
            )

    @staticmethod
    def _registrar_monto_distinto(*, order, wompi_id, amount_in_cents, currency, payment_method, receipt_url, payload):
        """Wompi cobró un monto que no es el total de la orden (V-0037: el comprador cambió la entrega con la ventana
        de pago abierta). La orden no queda pagada: el cobro se registra con su monto real y la administración recibe
        el aviso para reembolsarlo. Un evento repetido no avisa dos veces."""
        amount = Decimal(amount_in_cents) / 100
        # La orden ya está bloqueada: dos eventos del mismo cobro no se cruzan
        if Transaction.objects.filter(
            order=order, wompi_transaction_id=wompi_id, status=Transaction.Status.MONTO_DISTINTO
        ).exists():
            return
        # El intento que abrió esa ventana de pago, si sigue sin id de Wompi; si no, uno nuevo
        tx = (
            Transaction.objects.filter(
                order=order, status=Transaction.Status.PENDIENTE, wompi_transaction_id="", amount=amount
            )
            .order_by("-created_at")
            .first()
        ) or Transaction(order=order)
        tx.wompi_transaction_id = wompi_id
        tx.amount = amount
        tx.currency = currency[:3]
        tx.status = Transaction.Status.MONTO_DISTINTO
        tx.refund_reason = Transaction.RefundReason.MONTO_DISTINTO
        tx.payment_method = payment_method
        tx.receipt_url = receipt_url
        tx.wompi_response = payload
        tx.save()
        NotificationService.send(
            "PAYMENT_AMOUNT_MISMATCH",
            {
                "order_id": str(order.id),
                "transaction_id": str(tx.id),
                "wompi_transaction_id": wompi_id,
                "amount": str(amount),
                "currency": tx.currency,
                "order_total": str(order.total_amount),
            },
        )

    @staticmethod
    def _registrar_cobro_aparte(*, tx, order, payload, payment_method, receipt_url) -> None:
        """Wompi aprobó un cobro que no paga la orden (#S1): llegó cuando la orden ya no estaba por pagar o la orden ya
        estaba pagada con otro cobro. La orden no cambia; el cobro queda por reembolsar y la administración y el
        comprador reciben el aviso. Antes solo quedaba una línea en el registro del servidor."""
        reason = (
            Transaction.RefundReason.REPETIDO
            if order.status == Order.Status.PAGADO
            else Transaction.RefundReason.FUERA_DE_PLAZO
        )
        tx.status = Transaction.Status.POR_REEMBOLSAR
        tx.refund_reason = reason
        tx.payment_method = payment_method
        tx.receipt_url = receipt_url
        tx.wompi_response = payload
        tx.save()
        logger.warning(
            "Wompi webhook: cobro %s aprobado para la orden %s en estado %s; queda por reembolsar (%s)",
            tx.wompi_transaction_id, order.id, order.status, reason,
        )
        NotificationService.send(
            "PAYMENT_TO_REFUND",
            {
                "order_id": str(order.id),
                "transaction_id": str(tx.id),
                "wompi_transaction_id": tx.wompi_transaction_id,
                "amount": str(tx.amount),
                "reason": reason,
            },
        )

    @staticmethod
    def mark_refunded(*, tx, reference: str, admin=None) -> None:
        """Un cobro aparte (monto distinto o sin pedido por pagar) ya se devolvió: lo registra la administración con
        la referencia del reembolso o llega el evento de Wompi. La orden no cambia y el comprador recibe el aviso."""
        tx.status = Transaction.Status.REEMBOLSADO
        tx.refund_reference = reference[:120]
        tx.refunded_at = timezone.now()
        tx.refunded_by = admin
        tx.save(update_fields=["status", "refund_reference", "refunded_at", "refunded_by", "updated_at"])
        NotificationService.send(
            "PAYMENT_REFUNDED",
            {"order_id": str(tx.order_id), "transaction_id": str(tx.id), "amount": str(tx.amount)},
        )

    @staticmethod
    def _transaccion_del_evento(*, order, wompi_id, currency):
        """La transacción a la que se refiere el evento: la que ya tiene ese id de Wompi, el intento abierto sin id o,
        si no hay ninguno, una nueva (otro cobro sobre la misma orden)."""
        qs = Transaction.objects.select_for_update().filter(order=order).order_by("-created_at")
        tx = qs.filter(wompi_transaction_id=wompi_id).first() if wompi_id else None
        if tx is None:
            latest = qs.first()
            if latest and not latest.wompi_transaction_id:
                tx = latest
                tx.wompi_transaction_id = wompi_id
        return tx or Transaction.objects.create(
            order=order,
            wompi_transaction_id=wompi_id,
            amount=order.total_amount,
            currency=currency,
            status=Transaction.Status.PENDIENTE,
        )

    @staticmethod
    @transaction.atomic
    def process_wompi_webhook(*, payload: dict) -> bool:
        """Aplica un evento `transaction.updated` ya verificado. Devuelve True si cambió la orden."""
        data = payload.get("data") or {}
        tx_data = data.get("transaction") or {}
        wompi_id = tx_data.get("id") or ""
        status = (tx_data.get("status") or "").upper()
        reference = tx_data.get("reference") or ""
        amount_in_cents = tx_data.get("amount_in_cents")
        currency = tx_data.get("currency") or "COP"
        payment_method_type = (tx_data.get("payment_method_type") or "")[:120]
        receipt_url = (tx_data.get("receipt_url") or "")[:2048]

        if not reference:
            raise ValueError("Webhook sin referencia de orden.")
        try:
            uuid.UUID(str(reference))
        except ValueError:
            # Referencias que no generó la plataforma (p. ej. links de pago creados en el panel de Wompi):
            # filtrar por id con ellas lanzaba ValidationError y el webhook respondía 500.
            raise ValueError("Orden no encontrada para la referencia recibida.") from None

        order = Order.objects.select_for_update().prefetch_related("items", "items__artwork").filter(id=reference).first()
        if not order:
            raise ValueError("Orden no encontrada para la referencia recibida.")

        if currency != "COP" or amount_in_cents != PaymentService._amount_in_cents(order.total_amount):
            logger.warning(
                "Wompi webhook: monto %s %s no coincide con la orden %s (%s COP)",
                amount_in_cents, currency, order.id, order.total_amount,
            )
            aparte = (
                Transaction.objects.filter(order=order, wompi_transaction_id=wompi_id, status__in=COBROS_APARTE).first()
                if wompi_id and status in REFUND_EVENTS
                else None
            )
            if aparte is not None:
                PaymentService.mark_refunded(tx=aparte, reference=f"Wompi {status}")
                return False
            if status == "APPROVED" and isinstance(amount_in_cents, int):
                PaymentService._registrar_monto_distinto(
                    order=order, wompi_id=wompi_id, amount_in_cents=amount_in_cents, currency=currency,
                    payment_method=payment_method_type, receipt_url=receipt_url, payload=payload,
                )
                return False
            raise ValueError("El monto del pago no coincide con el total de la orden.")

        tx = PaymentService._transaccion_del_evento(order=order, wompi_id=wompi_id, currency=currency)
        anterior = tx.status

        # Un cobro que no pagó la orden: su reembolso lo cierra y nunca toca la orden (antes, el reembolso de un cobro
        # repetido marcaba como reembolsada la orden pagada y anulaba la liquidación del artista)
        if anterior in COBROS_APARTE:
            if status in REFUND_EVENTS:
                PaymentService.mark_refunded(tx=tx, reference=f"Wompi {status}")
            return False
        if anterior == Transaction.Status.REEMBOLSADO and tx.refund_reason:
            return False

        mapped_status = PaymentService._map_status(status, order_status=order.status)
        if (
            mapped_status == Transaction.Status.APROBADO
            and order.status != Order.Status.PENDIENTE
            and anterior not in SIGUIENTES
        ):
            PaymentService._registrar_cobro_aparte(
                tx=tx, order=order, payload=payload, payment_method=payment_method_type, receipt_url=receipt_url
            )
            return False
        if anterior in SIGUIENTES and mapped_status not in SIGUIENTES[anterior]:
            logger.info(
                "Wompi webhook: evento %s fuera de orden para la transacción %s (%s); se ignora",
                mapped_status, tx.id, anterior,
            )
            return False
        tx.status = mapped_status
        tx.payment_method = payment_method_type
        tx.receipt_url = receipt_url
        tx.wompi_response = payload
        tx.save(update_fields=["wompi_transaction_id", "status", "payment_method", "receipt_url", "wompi_response", "updated_at"])

        new_order_status = ORDER_TRANSITIONS.get((order.status, mapped_status))
        if new_order_status is None:
            if mapped_status != Transaction.Status.PENDIENTE:
                logger.info(
                    "Wompi webhook: evento %s ignorado para la orden %s en estado %s",
                    mapped_status, order.id, order.status,
                )
            return False

        order.status = new_order_status
        order.save(update_fields=["status", "updated_at"])
        released = {}
        # Una obra eliminada (artwork NULL) ya no tiene estado que actualizar: la orden conserva su copia
        if new_order_status == Order.Status.PAGADO:
            for item in order.items.exclude(artwork=None).select_related("artwork"):
                item.artwork.status = Artwork.Status.VENDIDA
                item.artwork.save(update_fields=["status", "updated_at"])
            shipping_service.al_pagarse(order)
            # Una compra de prueba del piloto (V-0036) no deja dinero por pagar al artista ni le avisa una venta
            if not order.is_pilot_test:
                payouts = PayoutService.create_for_paid_order(order)
                PaymentService._notify_artists_of_sale(order, payouts)
            # Si era la oferta al segundo postor de una subasta (#508), queda registrada como pagada
            Auction.objects.filter(
                second_offer_order=order, second_offer_status=Auction.SecondOfferStatus.OFRECIDA
            ).update(second_offer_status=Auction.SecondOfferStatus.PAGADA)
        elif new_order_status == Order.Status.CANCELADO:
            # La orden vigente de una subasta (la del ganador o la oferta al segundo postor, #508): un pago rechazado
            # no libera la obra antes del plazo. Mismo orden de bloqueo que el vencimiento: la orden, después la subasta
            auction = (
                Auction.objects.select_for_update().select_related("artwork", "seller")
                .filter(
                    Q(payment_order=order)
                    | Q(second_offer_order=order, second_offer_status=Auction.SecondOfferStatus.OFRECIDA)
                )
                .first()
                if order.order_type == Order.Type.SUBASTA
                else None
            )
            if auction is not None:
                AuctionService.handle_declined_payment(auction, order)
            else:
                released = MarketplaceService.release_cancelled_order(order)
        else:
            # REEMBOLSADO, la otra transición posible (ORDER_TRANSITIONS): el dinero volvió al comprador
            PayoutService.void_for_order(order)

        NotificationService.send(
            "PAYMENT_WEBHOOK",
            {
                "order_id": str(order.id),
                "wompi_transaction_id": wompi_id,
                "status": mapped_status,
                "amount_in_cents": amount_in_cents,
                "currency": currency,
                **released,
            },
        )
        return True

    @staticmethod
    def _map_status(wompi_status: str, *, order_status: str) -> str:
        if wompi_status == "APPROVED":
            return Transaction.Status.APROBADO
        # VOIDED es la anulación de un pago con tarjeta ya aprobado: el dinero vuelve al comprador. Sobre una orden
        # pagada equivale a un reembolso; si llega antes que la aprobación, es un pago que no se completó.
        if wompi_status == "VOIDED" and order_status == Order.Status.PAGADO:
            return Transaction.Status.REEMBOLSADO
        if wompi_status in {"DECLINED", "ERROR", "VOIDED"}:
            return Transaction.Status.RECHAZADO
        if wompi_status in {"REFUNDED", "REVERSED"}:
            return Transaction.Status.REEMBOLSADO
        return Transaction.Status.PENDIENTE

