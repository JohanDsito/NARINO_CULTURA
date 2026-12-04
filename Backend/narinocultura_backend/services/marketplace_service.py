from __future__ import annotations

import logging
from datetime import timedelta

from django.conf import settings
from django.db import transaction
from django.utils import timezone

from apps.artworks.models import Artwork
from apps.marketplace.models import Cart, CartItem, Order, OrderItem
from services import pilot_purchase, shipping_service
from services.notification_service import NotificationService
from utils.exceptions import PaymentInProgressError

logger = logging.getLogger("apps.marketplace")

# Tras abrir el pago, la ventana de Wompi puede seguir abierta con el total de ese momento: la entrega no cambia
# hasta que pase este tiempo (V-0037)
ENTREGA_FIJA_TRAS_ABRIR_EL_PAGO = timedelta(minutes=30)

# Lo que hace falta para agrupar el carrito por artista con sus «Envíos» sin una consulta por obra
_CON_ENVIOS = ("artwork", "artwork__artist", "artwork__artist__user", "artwork__artist__shipping_settings")


class MarketplaceService:
    @staticmethod
    def get_or_create_cart(*, user) -> Cart:
        cart, _ = Cart.objects.get_or_create(user=user)
        return cart

    @staticmethod
    @transaction.atomic
    def add_to_cart(*, user, artwork_id) -> CartItem:
        cart = MarketplaceService.get_or_create_cart(user=user)
        artwork = Artwork.objects.select_for_update().filter(id=artwork_id).first()
        if not artwork:
            raise ValueError("La obra no existe.")
        if artwork.status != Artwork.Status.DISPONIBLE:
            raise ValueError("La obra no está disponible para compra.")
        pilot_purchase.revisar_compra(user, [artwork])
        item, created = CartItem.objects.get_or_create(cart=cart, artwork=artwork)
        if not created:
            raise ValueError("La obra ya está en el carrito.")
        return item

    @staticmethod
    @transaction.atomic
    def remove_from_cart(*, user, artwork_id) -> None:
        cart = MarketplaceService.get_or_create_cart(user=user)
        deleted, _ = CartItem.objects.filter(cart=cart, artwork_id=artwork_id).delete()
        if not deleted:
            raise ValueError("La obra no está en el carrito.")

    @staticmethod
    def quote(*, user, address_id=None, deliveries: dict[str, str] | None = None) -> dict:
        """La cotización del carrito (V-0037): las obras por artista, sus formas de entrega para la dirección y, si ya
        se eligió cada una, el envío y el total. No reserva nada."""
        cart = MarketplaceService.get_or_create_cart(user=user)
        artworks = [
            item.artwork
            for item in CartItem.objects.select_related(*_CON_ENVIOS).filter(cart=cart).order_by("created_at")
        ]
        if not artworks:
            raise ValueError("El carrito está vacío.")
        address = shipping_service.direccion_de(user, address_id)
        grupos = shipping_service.agrupar([(a, a.price) for a in artworks], address)
        shipping_service.elegir(grupos, deliveries)
        return shipping_service.resumen(grupos)

    @staticmethod
    @transaction.atomic
    def checkout(*, user, order_type: str, address_id=None, deliveries=None, expected_total=None,
                 terms_version: str = "") -> Order:
        # Las órdenes de subasta las crea el cierre de la subasta; desde el carrito una SUBASTA reservaría
        # las obras sin plazo de pago (nada las vencería)
        if order_type != Order.Type.COMPRA_DIRECTA:
            raise ValueError("Desde el carrito solo se pueden hacer compras directas.")
        cart = MarketplaceService.get_or_create_cart(user=user)
        items = CartItem.objects.select_related(*_CON_ENVIOS).select_for_update(of=("self", "artwork")).filter(cart=cart)
        if not items.exists():
            raise ValueError("El carrito está vacío.")

        artworks = [i.artwork for i in items]
        for artwork in artworks:
            if artwork.status != Artwork.Status.DISPONIBLE:
                raise ValueError("Hay obras en el carrito que ya no están disponibles.")
        de_prueba = pilot_purchase.revisar_compra(user, artworks)

        if deliveries is None or expected_total is None:
            raise ValueError("Elige cómo recibir tus obras antes de pagar. Si usas la app, actualízala.")
        address = shipping_service.direccion_de(user, address_id)
        grupos = shipping_service.agrupar([(a, a.price) for a in artworks], address)
        shipping_service.elegir(grupos, deliveries)
        total = shipping_service.total(grupos)
        if total != expected_total:
            raise shipping_service.TotalChangedError(total)
        # La compra directa reserva las obras (INACTIVA) solo durante el plazo de pago: si no se paga,
        # expire_unpaid_direct_orders las devuelve al catálogo. Antes quedaban reservadas para siempre.
        due = timezone.now() + timedelta(hours=settings.DIRECT_ORDER_PAYMENT_HOURS)
        order = Order.objects.create(
            buyer=user,
            total_amount=total,
            status=Order.Status.PENDIENTE,
            order_type=order_type,
            payment_due_at=due,
            is_pilot_test=de_prueba,
            # V-0037 (G): la versión de los Términos que el comprador aceptó al pagar
            terms_version=terms_version,
        )
        for artwork in artworks:
            OrderItem.objects.create(order=order, artwork=artwork, price=artwork.price)
            artwork.status = Artwork.Status.INACTIVA
            artwork.save(update_fields=["status", "updated_at"])
        shipping_service.crear_envios(order, grupos, address)

        items.delete()
        NotificationService.send(
            "ORDER_CREATED",
            {"order_id": str(order.id), "buyer_id": str(user.id), "total_amount": str(order.total_amount), "order_type": order.order_type},
            user=user,
        )
        return order

    @staticmethod
    def _orden_por_entregar(*, user, order_id, lock: bool) -> Order:
        """La orden del comprador, todavía por pagar, a la que le falta (o le cambia) la entrega: la de una subasta
        ganada, o una compra directa de antes de la 1.15.0, que nació sin entrega y sin ella no se puede pagar."""
        qs = Order.objects.select_for_update() if lock else Order.objects.all()
        order = qs.filter(id=order_id, buyer=user).first()
        if order is None:
            raise LookupError("Orden no encontrada.")
        if order.order_type != Order.Type.SUBASTA and order.shipments.exists():
            raise ValueError("La entrega de una compra se elige en el carrito.")
        if order.status != Order.Status.PENDIENTE:
            raise ValueError("La orden no está en estado PENDIENTE.")
        if order.payment_due_at and order.payment_due_at <= timezone.now():
            raise ValueError("El plazo para pagar esta orden venció.")
        return order

    @staticmethod
    def _lineas_de(order) -> list:
        items = order.items.exclude(artwork=None).select_related(*_CON_ENVIOS)
        return [(item.artwork, item.price) for item in items]

    @staticmethod
    def quote_order(*, user, order_id, address_id=None, deliveries=None) -> dict:
        """Cotización de la entrega de una orden por pagar (V-0037): sus obras (en la subasta, la puja ganadora) más el
        envío."""
        order = MarketplaceService._orden_por_entregar(user=user, order_id=order_id, lock=False)
        address = shipping_service.direccion_de(user, address_id)
        grupos = shipping_service.agrupar(MarketplaceService._lineas_de(order), address)
        shipping_service.elegir(grupos, deliveries)
        return shipping_service.resumen(grupos)

    @staticmethod
    @transaction.atomic
    def set_order_delivery(*, user, order_id, address_id, deliveries, expected_total, terms_version: str = "") -> Order:
        """Fija la entrega de una orden por pagar y suma el envío al total. No se cambia con un pago en curso en Wompi
        ni hasta ENTREGA_FIJA_TRAS_ABRIR_EL_PAGO después de abrirlo: ese pago se cobraría por el total anterior."""
        order = MarketplaceService._orden_por_entregar(user=user, order_id=order_id, lock=True)
        pendientes = order.transactions.filter(status="PENDIENTE")
        if pendientes.exclude(wompi_transaction_id="").exists():
            raise PaymentInProgressError("Ya iniciaste el pago de esta orden: espera a que Wompi lo confirme o lo rechace para cambiar la entrega.")
        if pendientes.filter(updated_at__gt=timezone.now() - ENTREGA_FIJA_TRAS_ABRIR_EL_PAGO).exists():
            minutos = int(ENTREGA_FIJA_TRAS_ABRIR_EL_PAGO.total_seconds() // 60)
            raise PaymentInProgressError(
                f"Abriste el pago de esta orden hace poco. Para que no se cobre el total anterior, puedes cambiar la "
                f"entrega {minutos} minutos después de abrirlo, o terminar el pago con la entrega que elegiste."
            )
        address = shipping_service.direccion_de(user, address_id)
        grupos = shipping_service.agrupar(MarketplaceService._lineas_de(order), address)
        shipping_service.elegir(grupos, deliveries)
        total = shipping_service.total(grupos)
        if total != expected_total:
            raise shipping_service.TotalChangedError(total)
        order.shipments.all().delete()
        shipping_service.crear_envios(order, grupos, address)
        order.total_amount = total
        # La subasta ganada (o la compra de antes de la 1.15.0) acepta los Términos al elegir su entrega
        order.terms_version = terms_version or order.terms_version
        order.save(update_fields=["total_amount", "terms_version", "updated_at"])
        return order

    @staticmethod
    def pagos_en_curso():
        """Los pagos abiertos en Wompi que aún pueden aprobarse: transacciones PENDIENTE de órdenes por pagar. Con uno
        así no se cancela la orden ni se elimina la obra o la cuenta de quien compra (V-0037, H)."""
        from apps.payments.models import Transaction

        return Transaction.objects.filter(order__status=Order.Status.PENDIENTE, status=Transaction.Status.PENDIENTE)

    @staticmethod
    def payment_in_progress_for(artworks) -> bool:
        """True si alguna de las obras tiene una orden por pagar con un pago iniciado (transacción PENDIENTE).

        Solo informa (sin bloquear): lo usan las pantallas de confirmación del admin de Django; la decisión
        definitiva la toma cancel_pending_orders_for_artwork con las órdenes bloqueadas."""
        return MarketplaceService.pagos_en_curso().filter(order__items__artwork__in=artworks).exists()

    @staticmethod
    @transaction.atomic
    def cancel_pending_orders_for_artwork(artwork) -> int:
        """Cancela las órdenes por pagar que incluyen `artwork` (se va a eliminar) y libera sus otras obras.

        Las órdenes ya pagadas no se tocan: se conservan con la copia de la obra. Si alguna orden por pagar ya
        tiene un pago iniciado (transacción PENDIENTE), no se cancela nada y se lanza PaymentInProgressError (409):
        cancelarla dejaría el cobro hecho, sin obra y sin reembolso si Wompi lo aprueba después."""
        # Primero se bloquean las órdenes y después se revisan los pagos: PaymentService.initiate_payment bloquea la
        # misma orden antes de crear su transacción, así que o el pago ya existe y se ve aquí, o la orden queda
        # cancelada y initiate_payment la rechaza al recuperar el bloqueo.
        orders = list(Order.objects.select_for_update().filter(items__artwork=artwork, status=Order.Status.PENDIENTE))
        if MarketplaceService.pagos_en_curso().filter(order__in=orders).exists():
            raise PaymentInProgressError()
        cancelled = 0
        for order in orders:
            order.status = Order.Status.CANCELADO
            order.save(update_fields=["status", "updated_at"])
            for item in order.items.select_related("artwork").filter(artwork__isnull=False).exclude(artwork=artwork):
                if item.artwork.status == Artwork.Status.INACTIVA:
                    item.artwork.status = Artwork.Status.DISPONIBLE
                    item.artwork.save(update_fields=["status", "updated_at"])
            cancelled += 1
        return cancelled

    @staticmethod
    def release_cancelled_order(order) -> dict:
        """Libera las obras que reservaba una orden recién cancelada porque su pago falló o venció.

        - Las obras reservadas (INACTIVA) vuelven al catálogo.
        - En una compra directa, además, las que siguen disponibles vuelven al carrito del comprador: así puede
          pagarlas de nuevo sin buscarlas. Pagar otra vez abre una orden nueva, porque Wompi no deja reutilizar
          la referencia de un pago terminado.

        Devuelve los títulos que volvieron al carrito y los que ya no están disponibles, para el aviso al comprador
        (vacío en una orden de subasta o sin comprador)."""
        for item in order.items.select_related("artwork").exclude(artwork=None):
            if item.artwork.status == Artwork.Status.INACTIVA:
                item.artwork.status = Artwork.Status.DISPONIBLE
                item.artwork.save(update_fields=["status", "updated_at"])
        if order.order_type != Order.Type.COMPRA_DIRECTA or order.buyer is None:
            return {}
        cart = MarketplaceService.get_or_create_cart(user=order.buyer)
        returned, unavailable = [], []
        for item in order.items.select_related("artwork").order_by("artwork_title"):
            if item.artwork is not None and item.artwork.status == Artwork.Status.DISPONIBLE:
                CartItem.objects.get_or_create(cart=cart, artwork=item.artwork)
                returned.append(item.artwork_title)
            else:
                unavailable.append(item.artwork_title)
        return {"returned_to_cart": returned, "unavailable": unavailable}

    @staticmethod
    def expire_unpaid_direct_orders() -> int:
        """Cancela las compras directas cuyo plazo de pago venció y devuelve sus obras al catálogo.

        No toca una orden con un pago ya iniciado en Wompi (transacción PENDIENTE con id de Wompi, p. ej. un
        PSE en curso): ese pago se resuelve con el webhook, que la aprueba o la cancela y libera las obras."""
        from apps.payments.models import Transaction

        expired_ids = list(
            Order.objects.filter(
                order_type=Order.Type.COMPRA_DIRECTA,
                status=Order.Status.PENDIENTE,
                payment_due_at__lte=timezone.now(),
            ).values_list("id", flat=True)
        )
        expired = 0
        for order_id in expired_ids:
            with transaction.atomic():
                # Se vuelve a leer con bloqueo: el webhook de pago pudo confirmarla mientras tanto
                order = Order.objects.select_for_update().filter(id=order_id, status=Order.Status.PENDIENTE).first()
                if not order:
                    continue
                paying = Transaction.objects.filter(
                    order=order, status=Transaction.Status.PENDIENTE
                ).exclude(wompi_transaction_id="")
                if paying.exists():
                    continue
                order.status = Order.Status.CANCELADO
                order.save(update_fields=["status", "updated_at"])
                released = MarketplaceService.release_cancelled_order(order)
                NotificationService.send(
                    "ORDER_RESERVATION_EXPIRED",
                    {"order_id": str(order.id), "total_amount": str(order.total_amount), **released},
                    user=order.buyer,
                )
                expired += 1
        if expired:
            logger.info("Compras directas vencidas: %d", expired)
        return expired

