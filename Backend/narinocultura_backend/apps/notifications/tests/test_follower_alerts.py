"""Avisos a seguidores y favoritos (#38, #39, #23): solo bandeja, sin correo, sin datos de terceros."""
from datetime import timedelta
from decimal import Decimal
from unittest.mock import patch

from django.test import TestCase
from django.utils import timezone
from rest_framework.test import APITestCase

from apps.artists.models import Follow
from apps.artworks.models import Artwork
from apps.auctions.models import Auction, Bid
from apps.marketplace.models import Favorite
from apps.notifications.models import Notification, NotificationLog
from services.auction_service import AuctionService
from services.notification_emails import BUILDERS as EMAIL_BUILDERS
from services.notification_inbox import BUILDERS as INBOX_BUILDERS
from services.notification_inbox import build_inbox_items
from services.notification_service import NotificationService
from tests.factories import AdminUserFactory, ArtistProfileFactory, ArtworkFactory, UserFactory

NEW_TYPES = ("ARTWORK_APPROVED", "ARTWORK_PRICE_DROP")


def moderate_url(artwork_id):
    return f"/api/v1/admin/artworks/{artwork_id}/moderate/"


def inbox(user, notification_type=None):
    qs = Notification.objects.filter(recipient=user)
    return qs.filter(notification_type=notification_type) if notification_type else qs


def titles(user, notification_type):
    return list(inbox(user, notification_type).values_list("title", flat=True))


class ChannelTests(TestCase):
    def test_new_types_are_inbox_only(self):
        for notification_type in NEW_TYPES:
            self.assertIn(notification_type, INBOX_BUILDERS)
            self.assertNotIn(notification_type, EMAIL_BUILDERS)

    def test_new_types_leave_the_log_without_email(self):
        log = NotificationService.send("ARTWORK_APPROVED", {"artwork_id": "x"})
        with patch("services.notification_service.EmailService.send_template") as send:
            NotificationService.deliver(str(log.id))
        send.assert_not_called()
        log.refresh_from_db()
        self.assertEqual(log.status, NotificationLog.Status.SIN_CORREO)

    def test_unknown_or_invalid_artwork_id_creates_nothing(self):
        for notification_type in NEW_TYPES:
            self.assertEqual(build_inbox_items(notification_type, {"artwork_id": "no-es-uuid"}), [])
            self.assertEqual(build_inbox_items(notification_type, {}), [])


class ArtworkApprovedTests(APITestCase):
    def setUp(self):
        self.admin = AdminUserFactory()
        self.profile = ArtistProfileFactory()
        self.fan = UserFactory()
        self.other_fan = UserFactory()
        self.stranger = UserFactory()
        for fan in (self.fan, self.other_fan):
            Follow.objects.create(follower=fan, artist=self.profile)
        # El artista se sigue a sí mismo por un dato viejo: aun así no se avisa
        Follow.objects.create(follower=self.profile.user, artist=self.profile)
        self.artwork = ArtworkFactory(artist=self.profile, status=Artwork.Status.INACTIVA, title="Carnaval")
        self.client.force_authenticate(user=self.admin)

    def approve(self, artwork=None):
        return self.client.patch(moderate_url((artwork or self.artwork).id), {"status": "DISPONIBLE"}, format="json")

    def test_followers_are_notified_when_artwork_is_approved(self):
        self.assertEqual(self.approve().status_code, 200)
        for fan in (self.fan, self.other_fan):
            item = inbox(fan, "ARTWORK_APPROVED").get()
            self.assertIn("Carnaval", item.body)
            self.assertEqual(item.data["artwork_id"], str(self.artwork.id))
            self.assertEqual(item.data["url"], f"/artworks/{self.artwork.id}")
        self.assertEqual(inbox(self.stranger).count(), 0)

    def test_artist_is_not_notified_about_own_artwork(self):
        self.approve()
        self.assertEqual(inbox(self.profile.user).count(), 0)

    def test_payload_and_data_carry_no_personal_data(self):
        self.approve()
        log = NotificationLog.objects.get(notification_type="ARTWORK_APPROVED")
        blob = str(log.payload) + str(list(inbox(self.fan).values_list("data", flat=True)))
        for email in (self.fan.email, self.profile.user.email, self.admin.email):
            self.assertNotIn(email, blob)

    def test_no_duplicate_when_notice_already_exists_for_that_artwork(self):
        Notification.objects.create(
            recipient=self.fan, notification_type="ARTWORK_APPROVED", title="Previo",
            data={"artwork_id": str(self.artwork.id)},
        )
        self.approve()
        self.assertEqual(inbox(self.fan, "ARTWORK_APPROVED").count(), 1)
        self.assertEqual(inbox(self.other_fan, "ARTWORK_APPROVED").count(), 1)

    def test_unpublishing_and_republishing_does_not_repeat_the_notice(self):
        self.approve()
        self.client.patch(moderate_url(self.artwork.id), {"status": "INACTIVA"}, format="json")
        self.approve()
        self.assertEqual(inbox(self.fan, "ARTWORK_APPROVED").count(), 1)

    def test_another_artwork_still_notifies(self):
        self.approve()
        second = ArtworkFactory(artist=self.profile, status=Artwork.Status.INACTIVA)
        self.approve(second)
        self.assertEqual(inbox(self.fan, "ARTWORK_APPROVED").count(), 2)

    def test_unpublishing_notifies_nobody(self):
        published = ArtworkFactory(artist=self.profile, status=Artwork.Status.DISPONIBLE)
        self.client.patch(moderate_url(published.id), {"status": "INACTIVA"}, format="json")
        self.assertEqual(Notification.objects.count(), 0)


class ModerationTransitionTests(APITestCase):
    """Bug: la moderación dejaba volver DISPONIBLE una obra vendida o en subasta."""

    def setUp(self):
        self.client.force_authenticate(user=AdminUserFactory())

    def patch_status(self, artwork, new_status):
        return self.client.patch(moderate_url(artwork.id), {"status": new_status}, format="json")

    def test_sold_and_auctioned_artworks_cannot_be_moderated(self):
        for current in (Artwork.Status.VENDIDA, Artwork.Status.EN_SUBASTA):
            for target in ("DISPONIBLE", "INACTIVA"):
                artwork = ArtworkFactory(status=current)
                r = self.patch_status(artwork, target)
                self.assertEqual(r.status_code, 400, (current, target))
                self.assertIn("No se puede pasar una obra", r.data["detail"])
                artwork.refresh_from_db()
                self.assertEqual(artwork.status, current)
        self.assertEqual(Notification.objects.count(), 0)

    def test_same_status_is_rejected(self):
        for current in (Artwork.Status.DISPONIBLE, Artwork.Status.INACTIVA):
            self.assertEqual(self.patch_status(ArtworkFactory(status=current), current).status_code, 400)

    def test_inactive_to_available_and_back_are_allowed(self):
        artwork = ArtworkFactory(status=Artwork.Status.INACTIVA)
        self.assertEqual(self.patch_status(artwork, "DISPONIBLE").status_code, 200)
        self.assertEqual(self.patch_status(artwork, "INACTIVA").status_code, 200)
        artwork.refresh_from_db()
        self.assertEqual(artwork.status, Artwork.Status.INACTIVA)


class PriceDropTests(APITestCase):
    def setUp(self):
        self.profile = ArtistProfileFactory()
        self.artwork = ArtworkFactory(
            artist=self.profile, price="200000.00", status=Artwork.Status.DISPONIBLE, title="Máscara"
        )
        self.fan = UserFactory()
        self.stranger = UserFactory()
        Favorite.objects.create(user=self.fan, artwork=self.artwork)
        Favorite.objects.create(user=self.profile.user, artwork=self.artwork)
        self.client.force_authenticate(user=self.profile.user)

    def edit(self, price, artwork=None):
        # ?mine=true: el artista edita también sus obras que no están en el catálogo público
        url = f"/api/v1/artworks/{(artwork or self.artwork).id}/?mine=true"
        return self.client.patch(url, {"price": price}, format="json")

    def test_lowering_the_price_notifies_favorites_but_not_the_artist(self):
        self.assertEqual(self.edit("150000.00").status_code, 200)
        item = inbox(self.fan, "ARTWORK_PRICE_DROP").get()
        self.assertIn("Máscara", item.body)
        self.assertIn("$200.000 COP", item.body)
        self.assertIn("$150.000 COP", item.body)
        self.assertEqual(item.data["artwork_id"], str(self.artwork.id))
        self.assertEqual(inbox(self.profile.user).count(), 0)
        self.assertEqual(inbox(self.stranger).count(), 0)

    def test_raising_the_price_does_not_notify(self):
        self.edit("250000.00")
        self.assertEqual(Notification.objects.count(), 0)

    def test_same_price_does_not_notify(self):
        self.edit("200000.00")
        self.assertEqual(Notification.objects.count(), 0)

    def test_editing_something_else_does_not_notify(self):
        r = self.client.patch(f"/api/v1/artworks/{self.artwork.id}/", {"title": "Otro"}, format="json")
        self.assertEqual(r.status_code, 200)
        self.assertEqual(Notification.objects.count(), 0)

    def test_unavailable_artwork_does_not_notify(self):
        for current in (Artwork.Status.INACTIVA, Artwork.Status.EN_SUBASTA, Artwork.Status.VENDIDA):
            artwork = ArtworkFactory(artist=self.profile, price="200000.00", status=current)
            Favorite.objects.create(user=self.fan, artwork=artwork)
            self.assertEqual(self.edit("100000.00", artwork).status_code, 200)
        self.assertEqual(Notification.objects.count(), 0)


class AuctionAlertsTests(TestCase):
    def setUp(self):
        self.admin = AdminUserFactory()
        self.profile = ArtistProfileFactory()
        self.seller = self.profile.user
        self.fan = UserFactory()
        Follow.objects.create(follower=self.fan, artist=self.profile)
        Follow.objects.create(follower=self.seller, artist=self.profile)

    def pending(self):
        now = timezone.now()
        return AuctionService.create_auction(
            seller=self.seller, artwork=ArtworkFactory(artist=self.profile, title="Diablada"),
            base_price=Decimal("1000.00"), starts_at=now, ends_at=now + timedelta(days=1),
        )

    def test_approval_notifies_followers_but_not_the_artist_as_follower(self):
        AuctionService.approve_auction(auction=self.pending(), actor=self.admin)
        item = inbox(self.fan, "AUCTION_OPENED").get()
        self.assertEqual(item.title, "Nueva subasta de un artista que sigues")
        self.assertIn("Diablada", item.body)
        self.assertEqual(titles(self.seller, "AUCTION_OPENED"), ["Tu subasta fue aprobada"])

    def test_close_notifies_losing_bidders_once_without_winner_or_seller(self):
        auction = AuctionService.approve_auction(auction=self.pending(), actor=self.admin)
        first, second, winner = UserFactory(), UserFactory(), UserFactory()
        for bidder, amount in ((first, 2000), (second, 3000), (first, 4000), (second, 5000), (winner, 6000)):
            AuctionService.place_bid(auction=auction, bidder=bidder, amount=Decimal(amount))
        # El vendedor figura con una puja vieja: tampoco recibe el aviso de perdedor
        Bid.objects.create(auction=auction, bidder=self.seller, amount=Decimal("1500"))
        auction.refresh_from_db()
        AuctionService.close_auction(auction=auction, actor=self.admin)
        for loser in (first, second):
            self.assertEqual(titles(loser, "AUCTION_CLOSED"), ["La subasta terminó"])
        self.assertEqual(titles(winner, "AUCTION_CLOSED"), ["¡Ganaste la subasta!"])
        self.assertEqual(titles(self.seller, "AUCTION_CLOSED"), ["Tu subasta cerró"])
        self.assertEqual(inbox(self.fan, "AUCTION_CLOSED").count(), 0)

    def test_close_without_bids_notifies_only_the_seller(self):
        auction = AuctionService.approve_auction(auction=self.pending(), actor=self.admin)
        AuctionService.close_auction(auction=auction, actor=self.admin)
        self.assertEqual(Notification.objects.filter(notification_type="AUCTION_CLOSED").count(), 1)


class ExpiredApprovalTests(APITestCase):
    def setUp(self):
        self.profile = ArtistProfileFactory()
        now = timezone.now()
        self.artwork = ArtworkFactory(artist=self.profile, status=Artwork.Status.DISPONIBLE)
        self.auction = Auction.objects.create(
            artwork=self.artwork, seller=self.profile.user, base_price=Decimal("1000"), current_price=Decimal("1000"),
            starts_at=now - timedelta(days=2), ends_at=now - timedelta(minutes=1), status=Auction.Status.PENDIENTE,
        )

    def assert_untouched(self):
        self.auction.refresh_from_db()
        self.artwork.refresh_from_db()
        self.assertEqual(self.auction.status, Auction.Status.PENDIENTE)
        self.assertEqual(self.artwork.status, Artwork.Status.DISPONIBLE)
        self.assertEqual(Notification.objects.count(), 0)

    def test_service_rejects_an_expired_auction(self):
        with self.assertRaisesMessage(ValueError, "ya venció"):
            AuctionService.approve_auction(auction=self.auction, actor=AdminUserFactory())
        self.assert_untouched()

    def test_api_returns_400_for_an_expired_auction(self):
        self.client.force_authenticate(user=AdminUserFactory())
        r = self.client.post(f"/api/v1/auctions/{self.auction.id}/approve/")
        self.assertEqual(r.status_code, 400)
        self.assert_untouched()


class PendingAuctionLinkTests(TestCase):
    def test_admin_notice_points_to_the_auctions_page(self):
        admin = AdminUserFactory()
        items = build_inbox_items("AUCTION_PENDING", {"auction_id": "1", "artwork_title": "X"})
        self.assertEqual([i.data["url"] for i in items if i.recipient_id == admin.id], ["/admin/auctions"])


class AccountDeletionTests(APITestCase):
    def test_deleting_a_follower_account_leaves_none_of_their_alerts(self):
        profile = ArtistProfileFactory()
        fan = UserFactory()
        Follow.objects.create(follower=fan, artist=profile)
        artwork = ArtworkFactory(artist=profile, status=Artwork.Status.INACTIVA)
        self.client.force_authenticate(user=AdminUserFactory())
        self.client.patch(moderate_url(artwork.id), {"status": "DISPONIBLE"}, format="json")
        self.assertEqual(inbox(fan).count(), 1)
        email = fan.email
        self.client.force_authenticate(user=fan)
        r = self.client.delete("/api/v1/auth/delete-account/", {"password": "Test1234!"}, format="json")
        self.assertEqual(r.status_code, 204)
        self.assertEqual(Notification.objects.count(), 0)
        self.assertNotIn(email, str(list(NotificationLog.objects.values_list("payload", flat=True))))
