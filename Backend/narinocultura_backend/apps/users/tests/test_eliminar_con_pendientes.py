"""V-0037 (H): la cuenta no se elimina con algo por cerrar. El 409 trae la lista de lo que falta, en frases para la
persona, y no se borra nada."""
from datetime import timedelta
from decimal import Decimal

from django.utils import timezone
from rest_framework.test import APITestCase

from apps.auctions.models import Auction
from apps.marketplace.models import Order, OrderItem
from apps.payments.models import Transaction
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


def pago_en_curso(buyer, obra=None, status=Transaction.Status.PENDIENTE, orden=Order.Status.PENDIENTE):
    """Una compra por pagar con el pago abierto en Wompi (o, con otro `status`, ya respondido)."""
    order = Order.objects.create(buyer=buyer, total_amount=Decimal("100000.00"), status=orden)
    if obra is not None:
        OrderItem.objects.create(order=order, artwork=obra, price=Decimal("100000.00"))
    Transaction.objects.create(order=order, amount=Decimal("100000.00"), status=status)
    return order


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


    def test_va_ganando_subastas_activas_de_otros(self):
        luis = ArtistProfileFactory()
        subasta(luis, Auction.Status.ACTIVA, highest_bidder=self.carmen)
        # Cerrada, ya no la va ganando: si la ganó, cuenta como subasta ganada sin pagar
        subasta(luis, Auction.Status.CERRADA, highest_bidder=self.carmen)
        self.assertEqual(pendientes(self.carmen),
                         ["Vas ganando 1 subasta: espera a que cierre antes de eliminar tu cuenta."])
        # Quien vende no la va ganando
        self.assertEqual(pendientes(luis.user), ["Tienes 1 subasta activa: espera a que termine antes de eliminar tu cuenta."])
        subasta(self.ana, Auction.Status.ACTIVA, highest_bidder=self.carmen)
        self.assertEqual(pendientes(self.carmen),
                         ["Vas ganando 2 subastas: espera a que cierren antes de eliminar tu cuenta."])

    def test_pagos_en_curso_de_su_compra_o_de_una_obra_suya(self):
        obra = ArtworkFactory(artist=self.ana)
        orden = pago_en_curso(self.carmen, obra)
        # Dos intentos de la misma orden son un solo pago en curso
        Transaction.objects.create(order=orden, amount=Decimal("100000.00"))
        frase = "Hay 1 pago en curso: espera a que Wompi lo confirme o lo rechace antes de eliminar tu cuenta."
        self.assertEqual(pendientes(self.carmen), [frase])
        self.assertEqual(pendientes(self.ana.user), [frase])
        pago_en_curso(self.carmen, ArtworkFactory(artist=self.ana))
        self.assertEqual(pendientes(self.ana.user), [
            "Hay 2 pagos en curso: espera a que Wompi los confirme o los rechace antes de eliminar tu cuenta."
        ])

    def test_un_pago_respondido_o_de_una_orden_cerrada_no_cuenta(self):
        obra = ArtworkFactory(artist=self.ana)
        pago_en_curso(self.carmen, obra, status=Transaction.Status.RECHAZADO)
        pago_en_curso(self.carmen, obra, orden=Order.Status.CANCELADO)
        self.assertEqual(pendientes(self.carmen), [])
        self.assertEqual(pendientes(self.ana.user), [])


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

    def test_la_lista_trae_lo_que_frenarian_las_senales(self):
        # Antes, la puja ganadora y el pago en curso respondían otro 409 recién al borrar: ahora van en la lista
        carmen = UserFactory()
        subasta(ArtistProfileFactory(), Auction.Status.ACTIVA, highest_bidder=carmen)
        pago_en_curso(carmen, ArtworkFactory())
        self.client.force_authenticate(user=carmen)
        r = self.client.delete(URL, {"password": PASSWORD}, format="json")
        self.assertEqual((r.status_code, r.data["code"]), (409, "pending_items"))
        self.assertEqual(r.data["pending"], [
            "Hay 1 pago en curso: espera a que Wompi lo confirme o lo rechace antes de eliminar tu cuenta.",
            "Vas ganando 1 subasta: espera a que cierre antes de eliminar tu cuenta.",
        ])
        self.assertTrue(User.objects.filter(pk=carmen.pk).exists())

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
