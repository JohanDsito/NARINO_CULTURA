"""V-0037 (H): la cuenta no se elimina con algo por cerrar. El 409 trae la lista de lo que falta, en frases para la
persona, y no se borra nada."""
from datetime import timedelta
from decimal import Decimal

from django.utils import timezone
from rest_framework.test import APITestCase

from apps.auctions.models import Auction
from apps.marketplace.models import Order
from apps.shipping.models import Shipment
from apps.users.models import User
from services.pendientes_de_la_cuenta import pendientes
from tests.factories import ArtistProfileFactory, ArtworkFactory, UserFactory

PASSWORD = "Test1234!"
URL = "/api/v1/auth/delete-account/"


def envio(seller, buyer, status=Shipment.Status.POR_DESPACHAR, pagada=True):
    order = Order.objects.create(
        buyer=buyer, total_amount=Decimal("100000.00"),
        status=Order.Status.PAGADO if pagada else Order.Status.PENDIENTE,
    )
    return Shipment.objects.create(order=order, seller=seller, artist_name="Ana", method="ENVIO", status=status)


def subasta(artist, status, **campos):
    now = timezone.now()
    return Auction.objects.create(
        artwork=ArtworkFactory(artist=artist), seller=artist.user, base_price=Decimal("100000.00"),
        current_price=Decimal("100000.00"), starts_at=now - timedelta(hours=2), ends_at=now + timedelta(hours=2),
        status=status, **campos,
    )


def orden_de_subasta(buyer, status=Order.Status.PENDIENTE):
    return Order.objects.create(buyer=buyer, total_amount=Decimal("100000.00"), status=status,
                                order_type=Order.Type.SUBASTA)


class PendientesTests(APITestCase):
    def setUp(self):
        self.ana = ArtistProfileFactory()
        self.carmen = UserFactory()

    def test_sin_nada_pendiente_la_lista_esta_vacia(self):
        envio(self.ana.user, self.carmen, Shipment.Status.ENTREGADO)
        envio(self.ana.user, self.carmen, Shipment.Status.CANCELADO)
        # Una orden por pagar no cuenta: al eliminar la cuenta se cancela
        envio(self.ana.user, self.carmen, pagada=False)
        subasta(self.ana, Auction.Status.PENDIENTE)
        subasta(self.ana, Auction.Status.CERRADA, payment_order=orden_de_subasta(self.carmen, Order.Status.PAGADO))
        self.assertEqual(pendientes(self.ana.user), [])
        self.assertEqual(pendientes(self.carmen), [])

    def test_ventas_y_compras_sin_entregar(self):
        envio(self.ana.user, self.carmen)
        envio(self.ana.user, UserFactory(), Shipment.Status.ENVIADO)
        envio(self.ana.user, UserFactory(), Shipment.Status.LISTO_PARA_RECOGER)
        self.assertEqual(pendientes(self.ana.user),
                         ["Tienes 3 ventas por entregar: entrégalas antes de eliminar tu cuenta."])
        self.assertEqual(pendientes(self.carmen),
                         ["Tienes 1 compra sin entregar: espera a recibirla antes de eliminar tu cuenta."])

    def test_singulares_y_plurales(self):
        envio(self.ana.user, self.carmen)
        otra = ArtistProfileFactory()
        envio(otra.user, self.carmen)
        self.assertEqual(pendientes(self.ana.user),
                         ["Tienes 1 venta por entregar: entrégala antes de eliminar tu cuenta."])
        self.assertEqual(pendientes(self.carmen),
                         ["Tienes 2 compras sin entregar: espera a recibirlas antes de eliminar tu cuenta."])

    def test_un_reclamo_abierto_cuenta_para_los_dos(self):
        envio(self.ana.user, self.carmen, Shipment.Status.EN_RECLAMO)
        frase = "Tienes 1 reclamo abierto: espera a que se resuelva antes de eliminar tu cuenta."
        self.assertEqual(pendientes(self.ana.user), [frase])
        self.assertEqual(pendientes(self.carmen), [frase])
        envio(ArtistProfileFactory().user, self.carmen, Shipment.Status.EN_RECLAMO)
        self.assertEqual(pendientes(self.carmen),
                         ["Tienes 2 reclamos abiertos: espera a que se resuelvan antes de eliminar tu cuenta."])

    def test_subastas_propias_activas_o_esperando_el_pago(self):
        subasta(self.ana, Auction.Status.ACTIVA)
        subasta(self.ana, Auction.Status.CERRADA, payment_order=orden_de_subasta(self.carmen))
        self.assertEqual(pendientes(self.ana.user), [
            "Tienes 1 subasta activa: espera a que termine antes de eliminar tu cuenta.",
            "1 obra tuya subastada espera el pago: espera a que se pague o venza el plazo antes de eliminar tu cuenta.",
        ])
        subasta(self.ana, Auction.Status.ACTIVA)
        subasta(self.ana, Auction.Status.CERRADA, payment_order=orden_de_subasta(self.carmen, Order.Status.CANCELADO),
                second_offer_order=orden_de_subasta(UserFactory()))
        self.assertEqual(pendientes(self.ana.user), [
            "Tienes 2 subastas activas: espera a que terminen antes de eliminar tu cuenta.",
            "2 obras tuyas subastadas esperan el pago: espera a que se paguen o venza el plazo antes de eliminar tu "
            "cuenta.",
        ])

    def test_subastas_ganadas_y_ofertas_por_pagar(self):
        subasta(self.ana, Auction.Status.CERRADA, payment_order=orden_de_subasta(self.carmen))
        subasta(self.ana, Auction.Status.CERRADA, payment_order=orden_de_subasta(UserFactory(), Order.Status.CANCELADO),
                second_offer_order=orden_de_subasta(self.carmen))
        self.assertEqual(pendientes(self.carmen), [
            "Tienes 1 subasta ganada sin pagar: págala antes de eliminar tu cuenta.",
            "Tienes 1 oferta por tu puja sin responder: págala o recházala antes de eliminar tu cuenta.",
        ])
        subasta(self.ana, Auction.Status.CERRADA, payment_order=orden_de_subasta(self.carmen))
        subasta(self.ana, Auction.Status.CERRADA, payment_order=orden_de_subasta(UserFactory(), Order.Status.CANCELADO),
                second_offer_order=orden_de_subasta(self.carmen))
        self.assertEqual(pendientes(self.carmen), [
            "Tienes 2 subastas ganadas sin pagar: págalas antes de eliminar tu cuenta.",
            "Tienes 2 ofertas por tu puja sin responder: págalas o recházalas antes de eliminar tu cuenta.",
        ])


class EliminarConPendientesTests(APITestCase):
    def test_responde_409_con_la_lista_y_no_borra_nada(self):
        ana = ArtistProfileFactory()
        venta = envio(ana.user, UserFactory())
        subasta(ana, Auction.Status.ACTIVA)
        self.client.force_authenticate(user=ana.user)
        r = self.client.delete(URL, {"password": PASSWORD}, format="json")
        self.assertEqual(r.status_code, 409)
        self.assertEqual(r.data, {
            "detail": "Antes de eliminar tu cuenta, cierra lo que tienes pendiente.",
            "code": "pending_items",
            "pending": [
                "Tienes 1 venta por entregar: entrégala antes de eliminar tu cuenta.",
                "Tienes 1 subasta activa: espera a que termine antes de eliminar tu cuenta.",
            ],
        })
        self.assertTrue(User.objects.filter(pk=ana.user.pk).exists())
        self.assertTrue(Shipment.objects.filter(pk=venta.pk, seller=ana.user).exists())

    def test_la_contrasena_se_revisa_primero(self):
        ana = ArtistProfileFactory()
        envio(ana.user, UserFactory())
        self.client.force_authenticate(user=ana.user)
        r = self.client.delete(URL, {"password": "otra"}, format="json")
        self.assertEqual((r.status_code, r.data["detail"]), (400, "La contraseña no es correcta."))

    def test_con_todo_cerrado_se_elimina(self):
        ana = ArtistProfileFactory()
        venta = envio(ana.user, UserFactory(), Shipment.Status.ENTREGADO)
        self.client.force_authenticate(user=ana.user)
        r = self.client.delete(URL, {"password": PASSWORD}, format="json")
        self.assertEqual(r.status_code, 204)
        self.assertFalse(User.objects.filter(pk=ana.user.pk).exists())
        venta.refresh_from_db()
        self.assertIsNone(venta.seller)
