"""Pagos con cada medio de Wompi (#479): tarjeta, PSE, Nequi y botón Bancolombia, en compra directa y en subasta.

Para cada medio y cada estado final del webhook se revisan la orden, la reserva de la obra y la transacción (con su
medio de pago guardado). PSE, Nequi y el botón Bancolombia pasan por PENDING mientras la persona confirma en su banco o
en su teléfono: mientras tanto la orden sigue reservada y el vencimiento no la toca."""
from datetime import timedelta
from decimal import Decimal

from django.test import TestCase
from django.utils import timezone
from rest_framework.test import APIClient

from apps.artworks.models import Artwork
from apps.marketplace.models import CartItem, Order, OrderItem
from apps.payments.models import Transaction
from services.auction_service import AuctionService
from services.marketplace_service import MarketplaceService
from tests.factories import ArtworkFactory, UserFactory
from tests.wompi import signed_wompi_event

URL = "/api/v1/payments/wompi-webhook/"
# `payment_method_type` de Wompi para cada medio habilitado en la cuenta de comercio
MEDIOS = ["CARD", "PSE", "NEQUI", "BANCOLOMBIA_TRANSFER"]
PRECIO = Decimal("200000.00")
VENCER = {
    Order.Type.COMPRA_DIRECTA: MarketplaceService.expire_unpaid_direct_orders,
    Order.Type.SUBASTA: AuctionService.expire_unpaid_orders,
}


class MediosYEstadosTests(TestCase):
    def setUp(self):
        self.client = APIClient()
        self.buyer = UserFactory(role="COMPRADOR")

    def _orden(self, order_type):
        # La obra queda INACTIVA (reservada) mientras la orden espera el pago
        artwork = ArtworkFactory(status=Artwork.Status.INACTIVA, price=PRECIO)
        order = Order.objects.create(
            buyer=self.buyer,
            total_amount=PRECIO,
            order_type=order_type,
            payment_due_at=timezone.now() + timedelta(hours=2),
        )
        OrderItem.objects.create(order=order, artwork=artwork, price=PRECIO)
        # Lo que deja `initiate_payment` al abrir el checkout
        Transaction.objects.create(order=order, amount=PRECIO, currency="COP", status=Transaction.Status.PENDIENTE)
        return order, artwork

    def _evento(self, order, medio, status):
        tx = {
            "id": f"wompi-{medio}-{order.id}",
            "status": status,
            "reference": str(order.id),
            "amount_in_cents": int(PRECIO * 100),
            "currency": "COP",
            "payment_method_type": medio,
        }
        r = self.client.post(URL, signed_wompi_event(tx), format="json")
        self.assertEqual(r.status_code, 200)

    def _estado(self, order, artwork):
        order.refresh_from_db()
        artwork.refresh_from_db()
        tx = Transaction.objects.get(order=order)
        return order.status, artwork.status, tx.status, tx.payment_method

    def _vence(self, order):
        """Pasa el plazo de pago y corre la tarea que vence las órdenes de ese tipo."""
        Order.objects.filter(pk=order.pk).update(payment_due_at=timezone.now() - timedelta(minutes=1))
        return VENCER[order.order_type]()

    def test_aprobado_con_cada_medio_paga_la_orden_y_vende_la_obra(self):
        for order_type in Order.Type.values:
            for medio in MEDIOS:
                with self.subTest(order_type=order_type, medio=medio):
                    order, artwork = self._orden(order_type)
                    self._evento(order, medio, "APPROVED")
                    self.assertEqual(
                        self._estado(order, artwork),
                        (Order.Status.PAGADO, Artwork.Status.VENDIDA, Transaction.Status.APROBADO, medio),
                    )

    def test_en_curso_la_orden_sigue_reservada_y_no_vence_hasta_el_evento_final(self):
        for order_type in Order.Type.values:
            for medio in MEDIOS:
                with self.subTest(order_type=order_type, medio=medio):
                    order, artwork = self._orden(order_type)
                    self._evento(order, medio, "PENDING")
                    en_curso = (Order.Status.PENDIENTE, Artwork.Status.INACTIVA, Transaction.Status.PENDIENTE, medio)
                    self.assertEqual(self._estado(order, artwork), en_curso)
                    # El plazo pasa mientras la persona confirma en su banco: la orden no se cancela
                    self.assertEqual(self._vence(order), 0)
                    self.assertEqual(self._estado(order, artwork), en_curso)
                    # El evento final la resuelve, aunque el plazo ya haya pasado
                    self._evento(order, medio, "APPROVED")
                    self.assertEqual(self._estado(order, artwork)[:3], (Order.Status.PAGADO, Artwork.Status.VENDIDA, "APROBADO"))

    def test_rechazado_o_con_error_cancela_la_orden_y_libera_la_obra(self):
        for order_type in Order.Type.values:
            for medio in MEDIOS:
                for status in ("DECLINED", "ERROR", "VOIDED"):
                    with self.subTest(order_type=order_type, medio=medio, status=status):
                        order, artwork = self._orden(order_type)
                        self._evento(order, medio, "PENDING")
                        self._evento(order, medio, status)
                        self.assertEqual(
                            self._estado(order, artwork),
                            (Order.Status.CANCELADO, Artwork.Status.DISPONIBLE, Transaction.Status.RECHAZADO, medio),
                        )
                        # Solo la compra directa devuelve la obra al carrito; la de subasta no pasa por el carrito
                        en_carrito = CartItem.objects.filter(cart__user=self.buyer, artwork=artwork).exists()
                        self.assertEqual(en_carrito, order_type == Order.Type.COMPRA_DIRECTA)

    def test_una_tarjeta_anulada_despues_de_aprobada_reembolsa_la_orden(self):
        # VOIDED es la anulación de un pago con tarjeta: el dinero vuelve al comprador
        order, artwork = self._orden(Order.Type.COMPRA_DIRECTA)
        self._evento(order, "CARD", "APPROVED")
        self._evento(order, "CARD", "VOIDED")
        self.assertEqual(
            self._estado(order, artwork),
            (Order.Status.REEMBOLSADO, Artwork.Status.VENDIDA, Transaction.Status.REEMBOLSADO, "CARD"),
        )

    def test_un_rechazo_que_llega_despues_de_aprobado_no_cambia_nada(self):
        order, artwork = self._orden(Order.Type.COMPRA_DIRECTA)
        self._evento(order, "NEQUI", "APPROVED")
        self._evento(order, "NEQUI", "DECLINED")
        order.refresh_from_db()
        artwork.refresh_from_db()
        self.assertEqual((order.status, artwork.status), (Order.Status.PAGADO, Artwork.Status.VENDIDA))
        self.assertFalse(CartItem.objects.filter(cart__user=self.buyer).exists())
