"""Al eliminar la cuenta, el registro de notificaciones se conserva sin el correo ni el nombre de la persona."""
from rest_framework.test import APITestCase

from apps.notifications.models import NotificationLog
from apps.users.models import User
from services.notification_service import NotificationService
from tests.factories import UserFactory

PASSWORD = "Test1234!"


def log(payload, user=None):
    return NotificationLog.objects.create(
        user=user, notification_type="X", payload=payload, status=NotificationLog.Status.ENVIADO
    )


class ScrubPersonTests(APITestCase):
    def setUp(self):
        self.user = UserFactory(email="ana@test.com")
        self.other = UserFactory(email="luis@test.com")

    def test_removes_the_email_and_name_in_every_role(self):
        seller = log({"seller_email": "ana@test.com", "seller_name": "Ana", "artwork_title": "Obra"})
        winner = log({"winner_email": "ana@test.com", "winner_name": "Ana", "amount": "5"})
        registrant = log({"user_email": "ana@test.com", "user_name": "Ana", "event_id": "1"})
        artist = log({"artist_email": "ana@test.com", "artist_name": "Ana", "order": "2"})
        buyer = log({"buyer_email": "ana@test.com", "auction_id": "9"})

        self.assertEqual(NotificationService.scrub_person("ana@test.com"), 5)

        self.assertEqual(NotificationLog.objects.get(pk=seller.pk).payload, {"artwork_title": "Obra"})
        self.assertEqual(NotificationLog.objects.get(pk=winner.pk).payload, {"amount": "5"})
        self.assertEqual(NotificationLog.objects.get(pk=registrant.pk).payload, {"event_id": "1"})
        self.assertEqual(NotificationLog.objects.get(pk=artist.pk).payload, {"order": "2"})
        self.assertEqual(NotificationLog.objects.get(pk=buyer.pk).payload, {"auction_id": "9"})

    def test_matches_the_email_ignoring_upper_and_lower_case(self):
        mixed = log({"seller_email": "Ana@Test.COM", "seller_name": "Ana", "artwork_title": "Obra"})

        self.assertEqual(NotificationService.scrub_person("ana@test.com"), 1)

        self.assertEqual(NotificationLog.objects.get(pk=mixed.pk).payload, {"artwork_title": "Obra"})

    def test_keeps_the_other_person_in_the_same_record(self):
        both = log(
            {"seller_email": "ana@test.com", "seller_name": "Ana", "winner_email": "luis@test.com", "winner_name": "Luis"}
        )

        NotificationService.scrub_person("ana@test.com")

        self.assertEqual(
            NotificationLog.objects.get(pk=both.pk).payload, {"winner_email": "luis@test.com", "winner_name": "Luis"}
        )

    def test_leaves_records_of_other_people_untouched(self):
        other = log({"seller_email": "luis@test.com", "seller_name": "Luis"})
        without_personal_data = log({"event_id": "1"})

        self.assertEqual(NotificationService.scrub_person("ana@test.com"), 0)

        self.assertEqual(NotificationLog.objects.get(pk=other.pk).payload, {"seller_email": "luis@test.com", "seller_name": "Luis"})
        self.assertEqual(NotificationLog.objects.get(pk=without_personal_data.pk).payload, {"event_id": "1"})

    def test_a_name_without_its_email_is_not_a_match(self):
        orphan_name = log({"seller_name": "Ana"})

        self.assertEqual(NotificationService.scrub_person("ana@test.com"), 0)
        self.assertEqual(NotificationLog.objects.get(pk=orphan_name.pk).payload, {"seller_name": "Ana"})

    def test_deleting_the_account_scrubs_the_records_and_keeps_them(self):
        record = log({"winner_email": "ana@test.com", "winner_name": "Ana", "amount": "5"}, user=self.user)
        self.client.force_authenticate(user=self.user)

        r = self.client.delete("/api/v1/auth/delete-account/", {"password": PASSWORD}, format="json")

        self.assertEqual(r.status_code, 204)
        self.assertFalse(User.objects.filter(email="ana@test.com").exists())
        kept = NotificationLog.objects.get(pk=record.pk)
        self.assertEqual(kept.payload, {"amount": "5"})
        self.assertIsNone(kept.user)

    def test_an_account_that_cannot_be_deleted_keeps_its_records_intact(self):
        from decimal import Decimal

        from apps.marketplace.models import Order, OrderItem
        from tests.factories import ArtworkFactory

        artwork = ArtworkFactory(status="VENDIDA")
        artist = artwork.artist.user
        order = Order.objects.create(buyer=self.other, total_amount=Decimal("10.00"))
        OrderItem.objects.create(order=order, artwork=artwork, price=Decimal("10.00"))
        record = log({"seller_email": artist.email, "seller_name": "Artista"})
        self.client.force_authenticate(user=artist)

        r = self.client.delete("/api/v1/auth/delete-account/", {"password": PASSWORD}, format="json")

        self.assertEqual(r.status_code, 409)
        self.assertEqual(NotificationLog.objects.get(pk=record.pk).payload["seller_email"], artist.email)
