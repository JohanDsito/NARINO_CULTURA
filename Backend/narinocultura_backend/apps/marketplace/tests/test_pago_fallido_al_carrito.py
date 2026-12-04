"""Pago fallido o vencido (#479): las obras de la compra directa vuelven al carrito del comprador.

Antes, al fallar el pago la orden se cancelaba y las obras volvían solo al catálogo: quien regresaba al carrito no las
encontraba. Ahora vuelven las que siguen disponibles; las que ya no lo están se avisan. Pagar de nuevo abre una orden
nueva (Wompi no deja reutilizar la referencia de un pago terminado)."""
from datetime import timedelta
from decimal import Decimal

from django.test import TestCase
from django.utils import timezone
from rest_framework.test import APIClient

from apps.artworks.models import Artwork
from apps.marketplace.models import CartItem, Order, OrderItem
from apps.notifications.models import Notification
from apps.payments.models import Transaction
from services.marketplace_service import MarketplaceService
from services.notification_inbox import build_inbox_items
from tests.envios import comprar, envios
from tests.factories import ArtworkFactory, UserFactory
from tests.wompi import signed_wompi_event

URL = "/api/v1/payments/wompi-webhook/"


class PagoFallidoAlCarritoTests(TestCase):
    def setUp(self):
        self.client = APIClient()
        self.buyer = UserFactory(role="COMPRADOR")
        self.cuadro = ArtworkFactory(title="Volcán Galeras", status=Artwork.Status.INACTIVA, price=Decimal("100000.00"))
        self.vasija = ArtworkFactory(title="Vasija de barniz", status=Artwork.Status.INACTIVA, price=Decimal("50000.00"))

    def _orden(self, *obras, order_type=Order.Type.COMPRA_DIRECTA, minutes_left=120):
        total = sum((a.price for a in obras), Decimal("0.00"))
        order = Order.objects.create(
            buyer=self.buyer,
            total_amount=total,
            order_type=order_type,
            payment_due_at=timezone.now() + timedelta(minutes=minutes_left),
        )
        for artwork in obras:
            OrderItem.objects.create(order=order, artwork=artwork, price=artwork.price)
        Transaction.objects.create(order=order, amount=total, currency="COP", status=Transaction.Status.PENDIENTE)
        return order

    def _rechazo(self, order, status="DECLINED"):
        tx = {
            "id": f"wompi-{order.id}",
            "status": status,
            "reference": str(order.id),
            "amount_in_cents": int(order.total_amount * 100),
            "currency": "COP",
            "payment_method_type": "PSE",
        }
        self.assertEqual(self.client.post(URL, signed_wompi_event(tx), format="json").status_code, 200)

    def _carrito(self):
        return set(CartItem.objects.filter(cart__user=self.buyer).values_list("artwork__title", flat=True))

    def _aviso(self, tipo):
        return Notification.objects.get(recipient=self.buyer, notification_type=tipo)

    def test_pago_rechazado_las_obras_vuelven_al_carrito_y_se_avisa(self):
        order = self._orden(self.cuadro, self.vasija)
        self._rechazo(order)
        self.assertEqual(self._carrito(), {"Volcán Galeras", "Vasija de barniz"})
        aviso = self._aviso("PAYMENT_WEBHOOK")
        self.assertEqual(
            (aviso.title, aviso.body, aviso.data),
            (
                "Tu pago no se completó",
                "Volvieron a tu carrito «Vasija de barniz» y «Volcán Galeras»: puedes pagar de nuevo cuando quieras.",
                {"url": "/checkout"},
            ),
        )

    def test_la_que_ya_no_esta_disponible_no_vuelve_y_se_avisa(self):
        order = self._orden(self.cuadro, self.vasija)
        # Mientras tanto, un administrador retiró la vasija del catálogo
        Artwork.objects.filter(pk=self.vasija.pk).update(status=Artwork.Status.VENDIDA)
        self._rechazo(order, "ERROR")
        self.assertEqual(self._carrito(), {"Volcán Galeras"})
        self.assertEqual(
            self._aviso("PAYMENT_WEBHOOK").body,
            "Volvió a tu carrito «Volcán Galeras»: puedes pagar de nuevo cuando quieras. «Vasija de barniz» ya no está "
            "disponible.",
        )

    def test_si_ninguna_sigue_disponible_el_aviso_lleva_al_pedido(self):
        order = self._orden(self.cuadro, self.vasija)
        Artwork.objects.filter(pk__in=[self.cuadro.pk, self.vasija.pk]).update(status=Artwork.Status.VENDIDA)
        self._rechazo(order)
        self.assertEqual(self._carrito(), set())
        aviso = self._aviso("PAYMENT_WEBHOOK")
        self.assertEqual(
            (aviso.body, aviso.data),
            ("«Vasija de barniz» y «Volcán Galeras» ya no están disponibles.", {"order_id": str(order.id), "url": "/orders"}),
        )

    def test_si_ya_estaba_en_el_carrito_no_se_duplica(self):
        order = self._orden(self.cuadro)
        cart = MarketplaceService.get_or_create_cart(user=self.buyer)
        CartItem.objects.create(cart=cart, artwork=self.cuadro)
        self._rechazo(order)
        self.assertEqual(CartItem.objects.filter(cart=cart, artwork=self.cuadro).count(), 1)

    def test_pagar_de_nuevo_abre_una_orden_nueva_con_las_mismas_obras(self):
        order = self._orden(self.cuadro, self.vasija)
        self._rechazo(order)
        envios(self.cuadro.artist)
        envios(self.vasija.artist)
        nueva = comprar(self.buyer)
        self.assertNotEqual(nueva.id, order.id)
        self.assertEqual(nueva.total_amount, Decimal("150000.00"))
        self.assertEqual(self._carrito(), set())

    def test_una_orden_de_subasta_rechazada_no_pasa_por_el_carrito_ni_avisa_asi(self):
        order = self._orden(self.cuadro, order_type=Order.Type.SUBASTA)
        self._rechazo(order)
        self.assertEqual(self._carrito(), set())
        self.assertFalse(Notification.objects.filter(recipient=self.buyer, notification_type="PAYMENT_WEBHOOK").exists())

    def test_sin_comprador_la_orden_se_cancela_igual(self):
        order = self._orden(self.cuadro)
        self.buyer.delete()
        self._rechazo(order)
        order.refresh_from_db()
        self.cuadro.refresh_from_db()
        self.assertEqual((order.status, self.cuadro.status), (Order.Status.CANCELADO, Artwork.Status.DISPONIBLE))
        self.assertFalse(CartItem.objects.exists())

    def test_reserva_vencida_tambien_vuelve_al_carrito(self):
        self._orden(self.cuadro, self.vasija, minutes_left=-5)
        Artwork.objects.filter(pk=self.vasija.pk).update(status=Artwork.Status.VENDIDA)
        self.assertEqual(MarketplaceService.expire_unpaid_direct_orders(), 1)
        self.assertEqual(self._carrito(), {"Volcán Galeras"})
        self.assertEqual(
            self._aviso("ORDER_RESERVATION_EXPIRED").body,
            "No se completó el pago a tiempo. Volvió a tu carrito «Volcán Galeras»: puedes pagar de nuevo cuando "
            "quieras. «Vasija de barniz» ya no está disponible.",
        )


class AvisosAnterioresTests(TestCase):
    """Los eventos guardados antes de este cambio no traen la lista del carrito: el aviso queda como era."""

    def test_reserva_vencida_sin_lista_dice_que_volvieron_al_catalogo(self):
        order = Order.objects.create(buyer=UserFactory(), total_amount=Decimal("1.00"))
        (item,) = build_inbox_items("ORDER_RESERVATION_EXPIRED", {"order_id": str(order.id)})
        self.assertEqual(item.body, "No se completó el pago a tiempo y las obras de tu pedido volvieron al catálogo.")
        self.assertEqual(item.data, {"order_id": str(order.id), "url": "/orders"})

    def test_rechazo_sin_lista_no_avisa(self):
        order = Order.objects.create(buyer=UserFactory(), total_amount=Decimal("1.00"))
        self.assertEqual(build_inbox_items("PAYMENT_WEBHOOK", {"order_id": str(order.id), "status": "RECHAZADO"}), [])

    def test_rechazo_de_una_orden_que_ya_no_existe_no_avisa(self):
        payload = {"order_id": "00000000-0000-0000-0000-000000000000", "status": "RECHAZADO", "returned_to_cart": []}
        self.assertEqual(build_inbox_items("PAYMENT_WEBHOOK", payload), [])
