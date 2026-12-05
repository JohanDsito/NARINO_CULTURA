import json
import os
from decimal import Decimal
from io import StringIO
from unittest.mock import patch

from django.core.management import call_command
from django.core.management.base import CommandError
from django.test import TestCase
from django.utils import timezone

from apps.artworks.models import Artwork
from apps.marketplace.models import CartItem
from apps.payments.models import Payout
from services import shipment_service
from services.marketplace_service import MarketplaceService
from services.payment_service import PaymentService
from tests.envios import comprar, listo_para_vender
from tests.factories import ArtistProfileFactory, ArtworkFactory, UserFactory


def vencer(orden, ambiente="config.settings.e2e"):
    out = StringIO()
    with patch.dict(os.environ, {"DJANGO_SETTINGS_MODULE": ambiente}):
        call_command("e2e_vence_la_retencion", "--orden", str(orden), stdout=out)
    return json.loads(out.getvalue())


class VenceLaRetencionTests(TestCase):
    """V-0037: el comando de las pruebas e2e libera el pago de una orden entregada por el camino de la tarea."""

    def setUp(self):
        self.buyer = UserFactory()
        self.perfil = listo_para_vender(ArtistProfileFactory())
        obra = ArtworkFactory(artist=self.perfil, price=Decimal("100000.00"), status=Artwork.Status.DISPONIBLE)
        CartItem.objects.create(cart=MarketplaceService.get_or_create_cart(user=self.buyer), artwork=obra)
        self.order = comprar(self.buyer)
        PaymentService.initiate_payment(user=self.buyer, order_id=self.order.id)
        PaymentService.process_wompi_webhook(payload={"data": {"transaction": {
            "id": "wompi-e2e", "status": "APPROVED", "reference": str(self.order.id), "amount_in_cents": 10000000,
            "currency": "COP", "payment_method_type": "CARD",
        }}})
        self.payout = Payout.objects.get(order=self.order)

    def test_sin_entrega_no_libera_nada(self):
        self.assertEqual(vencer(self.order.id), {"por_pagar": 0})
        self.payout.refresh_from_db()
        self.assertEqual((self.payout.status, self.payout.release_at), (Payout.Status.RETENIDA, None))

    def test_entregada_queda_por_pagar_hoy(self):
        envio = self.order.shipments.get()
        shipment_service.marcar_listo(shipment_id=envio.id, user=self.perfil.user)
        shipment_service.confirmar_recibido(shipment_id=envio.id, user=self.buyer)
        self.payout.refresh_from_db()
        self.assertGreater(self.payout.release_at, timezone.localdate())

        self.assertEqual(vencer(self.order.id), {"por_pagar": 1})
        self.payout.refresh_from_db()
        self.assertEqual((self.payout.status, self.payout.release_at), (Payout.Status.PENDIENTE, timezone.localdate()))

    def test_se_niega_fuera_de_los_ambientes_de_prueba(self):
        with self.assertRaises(CommandError):
            vencer(self.order.id, ambiente="config.settings.production")
        self.payout.refresh_from_db()
        self.assertEqual(self.payout.status, Payout.Status.RETENIDA)
