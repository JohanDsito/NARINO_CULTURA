"""Borrar una obra (o el perfil o la cuenta de su artista) con una subasta viva.

Una subasta ACTIVA, o CERRADA con la orden del ganador sin pagar, frena el borrado (409): la cascada se llevaría las
pujas y la orden del ganador. Con la subasta PENDIENTE, CANCELADA, ya pagada o sin subasta, se borra como antes.
No usan nada exclusivo de SQLite: se verificaron una vez en local contra PostgreSQL 16 (todas pasan);
el CI las corre en SQLite."""
from datetime import timedelta
from decimal import Decimal
from unittest.mock import patch

from django.contrib.messages import get_messages
from django.test import TestCase
from django.urls import reverse
from django.utils import timezone
from rest_framework.test import APITestCase

from apps.artists.models import ArtistProfile
from apps.artworks.admin import ArtworkAdmin
from apps.artworks.models import Artwork
from apps.auctions.models import Auction, Bid
from apps.marketplace.models import Order, OrderItem
from apps.users.models import User
from tests.factories import AdminUserFactory, ArtistProfileFactory, ArtworkFactory, UserFactory

PASSWORD = "Test1234!"
AVISO = "subasta activa o adjudicada sin pagar"
ARTWORK = "/api/v1/artworks/{id}/"
ARTWORK_ADMIN_DELETE = "/api/v1/artworks/{id}/delete/"
MODERATE_DELETE = "/api/v1/admin/artworks/{id}/moderate/"
USER_DELETE = "/api/v1/admin/users/{id}/"
ACCOUNT_DELETE = "/api/v1/auth/delete-account/"
PROFILE = "/api/v1/artists/{slug}/"


def make_auction(artwork, status, *, order_status=None):
    """Subasta de la obra con una puja; si `order_status` viene, la subasta tiene la orden de pago del ganador."""
    bidder = UserFactory()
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
    if order_status:
        order = Order.objects.create(
            buyer=bidder,
            total_amount=Decimal("150000.00"),
            status=order_status,
            order_type=Order.Type.SUBASTA,
            payment_due_at=now + timedelta(hours=24),
        )
        OrderItem.objects.create(order=order, artwork=artwork, price=Decimal("150000.00"))
        Auction.objects.filter(pk=auction.pk).update(winner=bidder, payment_order=order)
        auction.refresh_from_db()
    return auction


class DeleteWithLiveAuctionTests(APITestCase):
    def setUp(self):
        self.profile = ArtistProfileFactory()
        self.artwork = ArtworkFactory(artist=self.profile, status=Artwork.Status.EN_SUBASTA)
        self.admin = AdminUserFactory()

    def assert_blocked(self, response):
        self.assertEqual(response.status_code, 409, response.data)
        self.assertEqual(response.data["detail"].code, "auction_in_progress")
        self.assertIn(AVISO, str(response.data["detail"]))

    def assert_auction_intact(self, auction, *, status, bids=1):
        auction.refresh_from_db()
        self.assertEqual(auction.status, status)
        self.assertEqual(auction.bids.count(), bids)
        self.assertTrue(Artwork.objects.filter(id=self.artwork.id).exists())

    # --- subasta ACTIVA con pujas: las cinco puertas ----------------------------------------------

    def test_the_owner_cannot_delete_an_artwork_in_an_active_auction(self):
        auction = make_auction(self.artwork, Auction.Status.ACTIVA)
        self.client.force_authenticate(user=self.profile.user)

        self.assert_blocked(self.client.delete(ARTWORK.format(id=self.artwork.id)))

        self.assert_auction_intact(auction, status=Auction.Status.ACTIVA)

    def test_the_admin_cannot_delete_it_either(self):
        auction = make_auction(self.artwork, Auction.Status.ACTIVA)
        self.client.force_authenticate(user=self.admin)

        for url in (ARTWORK_ADMIN_DELETE, MODERATE_DELETE):
            with self.subTest(url):
                self.assert_blocked(self.client.delete(url.format(id=self.artwork.id)))
                self.assert_auction_intact(auction, status=Auction.Status.ACTIVA)

    def test_deleting_the_artist_profile_is_blocked(self):
        auction = make_auction(self.artwork, Auction.Status.ACTIVA)
        self.client.force_authenticate(user=self.profile.user)

        self.assert_blocked(self.client.delete(PROFILE.format(slug=self.profile.slug)))

        self.assertTrue(ArtistProfile.objects.filter(id=self.profile.id).exists())
        self.assert_auction_intact(auction, status=Auction.Status.ACTIVA)

    def test_deleting_the_own_account_is_a_409_and_nothing_is_lost(self):
        auction = make_auction(self.artwork, Auction.Status.ACTIVA)
        self.client.force_authenticate(user=self.profile.user)

        r = self.client.delete(ACCOUNT_DELETE, {"password": PASSWORD}, format="json")

        # V-0037: la propia cuenta responde con la lista de lo pendiente antes de llegar a la señal
        self.assertEqual(r.status_code, 409)
        self.assertEqual(r.data["code"], "pending_items")
        self.assertEqual(r.data["pending"], ["Tienes 1 subasta activa: espera a que termine antes de eliminar tu cuenta."])
        self.assertTrue(User.objects.filter(id=self.profile.user_id).exists())
        self.assert_auction_intact(auction, status=Auction.Status.ACTIVA)

    def test_the_admin_deleting_the_user_is_blocked(self):
        auction = make_auction(self.artwork, Auction.Status.ACTIVA)
        self.client.force_authenticate(user=self.admin)

        self.assert_blocked(self.client.delete(USER_DELETE.format(id=self.profile.user_id)))

        self.assertTrue(User.objects.filter(id=self.profile.user_id).exists())
        self.assert_auction_intact(auction, status=Auction.Status.ACTIVA)

    def test_the_whole_transaction_rolls_back_the_other_artworks_too(self):
        other = ArtworkFactory(artist=self.profile)
        make_auction(self.artwork, Auction.Status.ACTIVA)
        self.client.force_authenticate(user=self.profile.user)

        self.client.delete(ACCOUNT_DELETE, {"password": PASSWORD}, format="json")

        self.assertTrue(Artwork.objects.filter(id=other.id).exists())

    # --- subasta CERRADA sin pagar --------------------------------------------------------------------

    def test_a_closed_auction_with_the_winner_order_unpaid_blocks_the_deletion(self):
        auction = make_auction(self.artwork, Auction.Status.CERRADA, order_status=Order.Status.PENDIENTE)
        self.client.force_authenticate(user=self.profile.user)

        self.assert_blocked(self.client.delete(ARTWORK.format(id=self.artwork.id)))

        self.assert_auction_intact(auction, status=Auction.Status.CERRADA)
        auction.payment_order.refresh_from_db()
        self.assertEqual(auction.payment_order.status, Order.Status.PENDIENTE)

    # --- lo que sigue pudiéndose borrar ------------------------------------------------------------

    def test_a_pending_auction_does_not_block_the_deletion(self):
        artwork = ArtworkFactory(artist=self.profile)
        make_auction(artwork, Auction.Status.PENDIENTE)
        self.client.force_authenticate(user=self.profile.user)

        self.assertEqual(self.client.delete(ARTWORK.format(id=artwork.id)).status_code, 204)
        self.assertFalse(Auction.objects.filter(artwork_id=artwork.id).exists())

    def test_a_cancelled_or_paid_auction_does_not_block_the_deletion(self):
        cancelled = ArtworkFactory(artist=self.profile)
        make_auction(cancelled, Auction.Status.CANCELADA)
        paid = ArtworkFactory(artist=self.profile, status=Artwork.Status.VENDIDA)
        make_auction(paid, Auction.Status.CERRADA, order_status=Order.Status.PAGADO)
        closed_without_order = ArtworkFactory(artist=self.profile)
        make_auction(closed_without_order, Auction.Status.CERRADA)
        self.client.force_authenticate(user=self.profile.user)

        for artwork in (cancelled, paid, closed_without_order):
            with self.subTest(artwork.status):
                self.assertEqual(self.client.delete(ARTWORK.format(id=artwork.id)).status_code, 204)

    def test_an_artwork_without_auction_is_deleted_as_before(self):
        artwork = ArtworkFactory(artist=self.profile)
        self.client.force_authenticate(user=self.profile.user)

        self.assertEqual(self.client.delete(ARTWORK.format(id=artwork.id)).status_code, 204)

    def test_the_active_auction_of_another_artwork_does_not_block_this_one(self):
        make_auction(self.artwork, Auction.Status.ACTIVA)
        free = ArtworkFactory()
        self.client.force_authenticate(user=self.admin)

        self.assertEqual(self.client.delete(ARTWORK_ADMIN_DELETE.format(id=free.id)).status_code, 204)


class EditWhileInAuctionTests(APITestCase):
    def setUp(self):
        self.profile = ArtistProfileFactory()
        self.artwork = ArtworkFactory(
            artist=self.profile, status=Artwork.Status.EN_SUBASTA, title="Volcán", price=Decimal("150000.00")
        )
        self.client.force_authenticate(user=self.profile.user)
        self.url = ARTWORK.format(id=self.artwork.id)

    def test_title_and_price_cannot_change_while_in_auction(self):
        for data in ({"title": "Otro título"}, {"price": "10.00"}, {"title": "Otro", "price": "10.00"}):
            with self.subTest(data):
                r = self.client.patch(self.url, data, format="json")
                self.assertEqual(r.status_code, 400)
                self.assertIn("en subasta", str(r.data["detail"]))
        self.artwork.refresh_from_db()
        self.assertEqual(self.artwork.title, "Volcán")
        self.assertEqual(self.artwork.price, Decimal("150000.00"))

    def test_other_fields_and_unchanged_values_are_accepted_while_in_auction(self):
        # La web manda siempre título y precio: con los mismos valores, la edición pasa
        r = self.client.patch(
            self.url, {"title": "Volcán", "price": "150000.00", "description": "Nueva descripción"}, format="json"
        )
        self.assertEqual(r.status_code, 200, r.data)
        self.artwork.refresh_from_db()
        self.assertEqual(self.artwork.description, "Nueva descripción")

    def test_title_and_price_change_normally_when_the_artwork_is_available(self):
        Artwork.objects.filter(id=self.artwork.id).update(status=Artwork.Status.DISPONIBLE)

        r = self.client.patch(self.url, {"title": "Otro título", "price": "99000.00"}, format="json")

        self.assertEqual(r.status_code, 200, r.data)
        self.artwork.refresh_from_db()
        self.assertEqual(self.artwork.title, "Otro título")


class AdminDeleteWithLiveAuctionTests(TestCase):
    """Django admin: la subasta viva sale como objeto protegido y, si aparece después, como mensaje (no un 500)."""

    def setUp(self):
        self.root = User.objects.create_superuser(email="root@test.com", password=PASSWORD, role="ADMINISTRADOR")
        self.client.force_login(self.root)
        self.profile = ArtistProfileFactory()
        self.artwork = ArtworkFactory(artist=self.profile, status=Artwork.Status.EN_SUBASTA)
        self.auction = make_auction(self.artwork, Auction.Status.ACTIVA)

    def assert_nothing_deleted(self):
        self.auction.refresh_from_db()
        self.assertEqual(self.auction.bids.count(), 1)
        self.assertTrue(Artwork.objects.filter(id=self.artwork.id).exists())

    def test_the_confirmation_page_protects_the_artwork_profile_and_user(self):
        for name, obj in (
            ("admin:artworks_artwork_delete", self.artwork),
            ("admin:artists_artistprofile_delete", self.profile),
            ("admin:users_user_delete", self.profile.user),
        ):
            with self.subTest(name):
                url = reverse(name, args=[obj.pk])
                page = self.client.get(url)
                sent = self.client.post(url, {"post": "yes"})

                self.assertContains(page, AVISO)
                self.assertEqual(sent.status_code, 200)  # no redirige: no se borró
                self.assert_nothing_deleted()

    def test_the_bulk_action_is_blocked_too(self):
        url = reverse("admin:artworks_artwork_changelist")

        r = self.client.post(url, {"action": "delete_selected", "_selected_action": [self.artwork.pk], "post": "yes"})

        self.assertEqual(r.status_code, 200)
        self.assertContains(r, AVISO)
        self.assert_nothing_deleted()

    def test_if_the_auction_appears_after_the_confirmation_the_error_is_a_message(self):
        url = reverse("admin:artworks_artwork_delete", args=[self.artwork.pk])
        no_protected = ([], {}, set(), [])

        with patch.object(ArtworkAdmin, "get_deleted_objects", return_value=no_protected):
            r = self.client.post(url, {"post": "yes"}, follow=True)

        self.assertEqual(r.status_code, 200)
        self.assertIn(AVISO, " ".join(str(m) for m in get_messages(r.wsgi_request)))
        self.assert_nothing_deleted()

    def test_a_paid_closed_auction_does_not_protect_the_artwork(self):
        paid = ArtworkFactory(artist=self.profile, status=Artwork.Status.VENDIDA)
        make_auction(paid, Auction.Status.CERRADA, order_status=Order.Status.PAGADO)

        url = reverse("admin:artworks_artwork_delete", args=[paid.pk])
        self.assertNotContains(self.client.get(url), AVISO)
