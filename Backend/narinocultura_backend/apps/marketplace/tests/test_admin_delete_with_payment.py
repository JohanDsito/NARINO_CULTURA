"""Borrar desde /admin/ (Django) con un pago en curso: no se borra nada y el aviso sale en pantalla, no un 500."""
from unittest.mock import patch

from django.contrib.messages import get_messages
from django.test import TestCase
from django.urls import reverse

from apps.artists.admin import ArtistProfileAdmin
from apps.artworks.admin import ArtworkAdmin
from apps.artworks.models import Artwork
from apps.marketplace.models import Order
from apps.marketplace.tests.test_delete_with_payment import pending_order
from apps.users.models import User
from tests.factories import ArtistProfileFactory, ArtworkFactory, UserFactory

AVISO = "pago en curso"


class AdminDeleteWithPaymentTests(TestCase):
    def setUp(self):
        self.root = User.objects.create_superuser(email="root@test.com", password="Test1234!", role="ADMINISTRADOR")
        self.client.force_login(self.root)
        self.profile = ArtistProfileFactory()
        self.artwork = ArtworkFactory(artist=self.profile, status=Artwork.Status.INACTIVA)

    def confirm(self, url_name, obj):
        """Abre la confirmación y la envía como lo hace el navegador."""
        url = reverse(url_name, args=[obj.pk])
        page = self.client.get(url)
        sent = self.client.post(url, {"post": "yes"})
        return page, sent

    def assert_nothing_deleted(self, order):
        order.refresh_from_db()
        self.assertEqual(order.status, Order.Status.PENDIENTE)
        self.assertTrue(Artwork.objects.filter(id=self.artwork.id).exists())

    def test_the_confirmation_page_lists_the_payment_as_a_protected_object(self):
        order = pending_order(self.artwork, paying=True)

        for name, obj in (
            ("admin:artworks_artwork_delete", self.artwork),
            ("admin:artists_artistprofile_delete", self.profile),
            ("admin:users_user_delete", self.profile.user),
        ):
            with self.subTest(name):
                page, sent = self.confirm(name, obj)

                self.assertEqual(page.status_code, 200)
                self.assertContains(page, AVISO)
                self.assertEqual(sent.status_code, 200)  # no redirige: no se borró
                self.assertNotContains(sent, "se eliminó correctamente")
                self.assert_nothing_deleted(order)
        self.assertTrue(User.objects.filter(id=self.profile.user_id).exists())

    def test_the_bulk_delete_action_is_blocked_too(self):
        order = pending_order(self.artwork, paying=True)
        url = reverse("admin:artworks_artwork_changelist")

        r = self.client.post(url, {"action": "delete_selected", "_selected_action": [self.artwork.pk], "post": "yes"})

        self.assertEqual(r.status_code, 200)
        self.assertContains(r, AVISO)
        self.assert_nothing_deleted(order)

    def test_without_a_started_payment_the_admin_deletes_and_cancels_the_order(self):
        order = pending_order(self.artwork)

        _, sent = self.confirm("admin:artworks_artwork_delete", self.artwork)

        self.assertEqual(sent.status_code, 302)
        self.assertFalse(Artwork.objects.filter(id=self.artwork.id).exists())
        order.refresh_from_db()
        self.assertEqual(order.status, Order.Status.CANCELADO)

    def test_the_bulk_delete_action_works_without_a_payment_in_progress(self):
        order = pending_order(self.artwork)
        url = reverse("admin:artworks_artwork_changelist")

        r = self.client.post(url, {"action": "delete_selected", "_selected_action": [self.artwork.pk], "post": "yes"})

        self.assertEqual(r.status_code, 302)
        self.assertFalse(Artwork.objects.filter(id=self.artwork.id).exists())
        order.refresh_from_db()
        self.assertEqual(order.status, Order.Status.CANCELADO)

    def test_a_user_without_artworks_in_payment_is_deleted_normally(self):
        pending_order(ArtworkFactory(status=Artwork.Status.INACTIVA), paying=True)
        other = UserFactory()

        _, sent = self.confirm("admin:users_user_delete", other)

        self.assertEqual(sent.status_code, 302)
        self.assertFalse(User.objects.filter(id=other.id).exists())

    def test_if_the_payment_starts_after_the_confirmation_the_error_is_a_message_not_a_500(self):
        order = pending_order(self.artwork, paying=True)
        url = reverse("admin:artworks_artwork_delete", args=[self.artwork.pk])
        no_protected = ([], {}, set(), [])  # lo que vería la confirmación justo antes de iniciarse el pago

        with patch.object(ArtworkAdmin, "get_deleted_objects", return_value=no_protected):
            r = self.client.post(url, {"post": "yes"}, follow=True)

        self.assertEqual(r.status_code, 200)
        self.assertIn(AVISO, " ".join(str(m) for m in get_messages(r.wsgi_request)))
        self.assert_nothing_deleted(order)

    def test_the_bulk_action_also_shows_the_error_as_a_message(self):
        order = pending_order(self.artwork, paying=True)
        url = reverse("admin:artworks_artwork_changelist")
        no_protected = ([], {}, set(), [])

        with patch.object(ArtworkAdmin, "get_deleted_objects", return_value=no_protected):
            r = self.client.post(
                url, {"action": "delete_selected", "_selected_action": [self.artwork.pk], "post": "yes"}, follow=True
            )

        self.assertEqual(r.status_code, 200)
        self.assertIn(AVISO, " ".join(str(m) for m in get_messages(r.wsgi_request)))
        self.assert_nothing_deleted(order)

    def test_the_artist_profile_admin_also_turns_the_error_into_a_message(self):
        order = pending_order(self.artwork, paying=True)
        url = reverse("admin:artists_artistprofile_delete", args=[self.profile.pk])
        no_protected = ([], {}, set(), [])

        with patch.object(ArtistProfileAdmin, "get_deleted_objects", return_value=no_protected):
            r = self.client.post(url, {"post": "yes"}, follow=True)

        self.assertEqual(r.status_code, 200)
        self.assertIn(AVISO, " ".join(str(m) for m in get_messages(r.wsgi_request)))
        self.assert_nothing_deleted(order)
