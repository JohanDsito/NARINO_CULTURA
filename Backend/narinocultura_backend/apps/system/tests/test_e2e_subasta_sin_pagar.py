import json
import os
from io import StringIO
from unittest.mock import patch

from django.core.management import call_command
from django.core.management.base import CommandError
from django.test import TestCase
from django.utils import timezone

from apps.artworks.models import Artwork
from apps.auctions.models import Auction
from apps.marketplace.models import Order
from apps.users.models import User
from services.marketplace_service import MarketplaceService


def escenario(ambiente="config.settings.e2e", *extra):
    out = StringIO()
    with patch.dict(os.environ, {"DJANGO_SETTINGS_MODULE": ambiente}):
        call_command("e2e_subasta_sin_pagar", "--clave", "Clave-e2e-1", *extra, stdout=out)
    return json.loads(out.getvalue())


class EscenarioSubastaSinPagarTests(TestCase):
    """#508: el comando de las pruebas e2e deja la obra ofrecida al segundo postor por los caminos reales."""

    def test_se_niega_fuera_de_los_ambientes_de_prueba(self):
        with self.assertRaises(CommandError) as ctx:
            escenario("config.settings.production")
        self.assertIn("e2e_subasta_sin_pagar solo corre", str(ctx.exception))
        self.assertFalse(User.objects.exists())

    def test_el_ganador_no_paga_y_la_obra_se_ofrece_al_segundo(self):
        datos = escenario()

        subasta = Auction.objects.get(artwork__title=datos["obra"])
        self.assertEqual(subasta.status, Auction.Status.CERRADA)
        self.assertEqual(subasta.winner.email, datos["ganador"])
        self.assertEqual(subasta.payment_order.status, Order.Status.CANCELADO)
        self.assertEqual(subasta.second_offer_to.email, datos["segundo"])
        self.assertEqual(subasta.second_offer_status, Auction.SecondOfferStatus.OFRECIDA)
        self.assertEqual(str(subasta.second_offer_order_id), datos["orden"])

        oferta = Order.objects.get(id=datos["orden"])
        self.assertEqual(oferta.status, Order.Status.PENDIENTE)
        self.assertEqual(oferta.buyer.email, datos["segundo"])
        self.assertEqual(oferta.total_amount, 150000)
        self.assertEqual(subasta.artwork.status, Artwork.Status.INACTIVA)

        ganador = User.objects.get(email=datos["ganador"])
        self.assertEqual(ganador.unpaid_auction_wins, 1)
        for correo in (datos["artista"], datos["ganador"], datos["segundo"]):
            self.assertTrue(User.objects.get(email=correo).check_password("Clave-e2e-1"))

    def test_sin_vencer_el_ganador_queda_con_su_orden_pendiente_y_dentro_del_plazo(self):
        datos = escenario("config.settings.e2e", "--sin-vencer")

        subasta = Auction.objects.get(artwork__title=datos["obra"])
        self.assertEqual(str(subasta.payment_order_id), datos["orden"])
        orden = subasta.payment_order
        self.assertEqual((orden.status, orden.buyer.email, orden.total_amount), (Order.Status.PENDIENTE, datos["ganador"], 200000))
        self.assertGreater(orden.payment_due_at, timezone.now())
        self.assertIsNone(subasta.second_offer_to)
        self.assertEqual(subasta.artwork.status, Artwork.Status.INACTIVA)
        # V-0037: sin entrega elegida, todavía no se puede pagar; la artista ofrece recoger en su taller
        self.assertFalse(orden.shipments.exists())
        opciones = MarketplaceService.quote_order(user=orden.buyer, order_id=orden.id)["groups"][0]["options"]
        self.assertEqual([(o["method"], o["available"]) for o in opciones], [("ENVIO", False), ("RECOGER", True)])

    def test_cada_corrida_usa_cuentas_nuevas(self):
        primera, segunda = escenario(), escenario()
        self.assertNotEqual(primera["ganador"], segunda["ganador"])
        self.assertNotEqual(primera["segundo"], segunda["segundo"])
