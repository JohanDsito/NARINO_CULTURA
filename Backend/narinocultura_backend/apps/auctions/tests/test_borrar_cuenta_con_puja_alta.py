"""Una cuenta con la puja más alta en una subasta activa no se elimina hasta que la subasta cierre (409), por ninguna
puerta: la propia cuenta, el admin de la API ni el de Django."""
from datetime import timedelta
from decimal import Decimal
from unittest.mock import patch

from django.contrib.admin.sites import AdminSite
from django.contrib.messages import get_messages
from django.test import RequestFactory, TestCase
from django.utils import timezone
from rest_framework.test import APITestCase

from apps.auctions.models import Auction, Bid
from apps.users.admin import UserAdmin
from apps.users.models import User
from tests.factories import AdminUserFactory, ArtistProfileFactory, ArtworkFactory, UserFactory

PASSWORD = "Test1234!"
AVISO = "La cuenta tiene la puja más alta en una subasta activa: se podrá eliminar cuando la subasta cierre."


def subasta_con_puja(bidder, status=Auction.Status.ACTIVA):
    artwork = ArtworkFactory(artist=ArtistProfileFactory())
    now = timezone.now()
    auction = Auction.objects.create(
        artwork=artwork,
        seller=artwork.artist.user,
        base_price=Decimal("100000.00"),
        current_price=Decimal("150000.00"),
        starts_at=now - timedelta(hours=2),
        ends_at=now + timedelta(hours=2),
        status=status,
        highest_bidder=bidder,
    )
    Bid.objects.create(auction=auction, bidder=bidder, amount=Decimal("150000.00"))
    return auction


class BorrarCuentaConPujaAltaTests(APITestCase):
    def setUp(self):
        self.postor = UserFactory()
        self.subasta = subasta_con_puja(self.postor)

    def test_la_propia_cuenta_no_se_elimina_mientras_va_ganando(self):
        self.client.force_authenticate(user=self.postor)
        r = self.client.delete("/api/v1/auth/delete-account/", {"password": PASSWORD}, format="json")
        # V-0037 (H): va en la lista de lo pendiente, antes de intentar el borrado
        self.assertEqual((r.status_code, r.data["code"]), (409, "pending_items"))
        self.assertEqual(r.data["pending"], ["Vas ganando 1 subasta: espera a que cierre antes de eliminar tu cuenta."])
        self.assertTrue(User.objects.filter(pk=self.postor.pk).exists())
        self.subasta.refresh_from_db()
        self.assertEqual(self.subasta.highest_bidder_id, self.postor.pk)

    def test_si_pasa_a_ir_ganando_despues_de_la_revision_la_senal_la_frena(self):
        self.client.force_authenticate(user=self.postor)
        with patch("apps.users.views.pendientes", return_value=[]):
            r = self.client.delete("/api/v1/auth/delete-account/", {"password": PASSWORD}, format="json")
        self.assertEqual(r.status_code, 409)
        self.assertEqual((r.data["detail"], r.data["code"]), (AVISO, "leading_bid"))
        self.assertTrue(User.objects.filter(pk=self.postor.pk).exists())
        self.subasta.refresh_from_db()
        self.assertEqual(self.subasta.highest_bidder_id, self.postor.pk)

    def test_el_admin_de_la_api_tampoco_la_elimina(self):
        self.client.force_authenticate(user=AdminUserFactory())
        r = self.client.delete(f"/api/v1/admin/users/{self.postor.id}/")
        self.assertEqual(r.status_code, 409)
        self.assertEqual(r.data["detail"], AVISO)
        self.assertTrue(User.objects.filter(pk=self.postor.pk).exists())

    def test_cuando_la_subasta_ya_no_esta_activa_se_puede_eliminar(self):
        Auction.objects.filter(pk=self.subasta.pk).update(status=Auction.Status.CANCELADA)
        self.client.force_authenticate(user=self.postor)
        r = self.client.delete("/api/v1/auth/delete-account/", {"password": PASSWORD}, format="json")
        self.assertEqual(r.status_code, 204)
        self.assertFalse(User.objects.filter(pk=self.postor.pk).exists())

    def test_quien_pujo_pero_no_va_ganando_se_puede_eliminar(self):
        otro = UserFactory()
        Bid.objects.create(auction=self.subasta, bidder=otro, amount=Decimal("120000.00"))
        self.client.force_authenticate(user=otro)
        r = self.client.delete("/api/v1/auth/delete-account/", {"password": PASSWORD}, format="json")
        self.assertEqual(r.status_code, 204)


class AdminDeDjangoTests(TestCase):
    def setUp(self):
        self.postor = UserFactory()
        subasta_con_puja(self.postor)
        self.admin = UserAdmin(User, AdminSite())
        self.request = RequestFactory().post("/admin/users/user/")
        self.request.user = AdminUserFactory(is_superuser=True)
        self.request.session = {}
        from django.contrib.messages.storage.fallback import FallbackStorage

        self.request._messages = FallbackStorage(self.request)

    def test_la_confirmacion_lo_muestra_como_protegido_y_no_lo_borra(self):
        _, _, _, protegido = self.admin.get_deleted_objects([self.postor], self.request)
        self.assertIn(AVISO, protegido)
        self.admin.delete_model(self.request, self.postor)
        self.assertTrue(User.objects.filter(pk=self.postor.pk).exists())
        self.assertIn(AVISO, [str(m) for m in get_messages(self.request)])

    def test_sin_subasta_activa_no_hay_nada_protegido_por_esto(self):
        libre = UserFactory()
        _, _, _, protegido = self.admin.get_deleted_objects([libre], self.request)
        self.assertNotIn(AVISO, protegido)
