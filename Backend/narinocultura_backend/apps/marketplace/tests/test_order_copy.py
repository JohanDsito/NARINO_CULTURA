"""Las órdenes conservan la copia de la obra y del artista: siguen sirviendo aunque la obra o la cuenta desaparezcan."""
import importlib
from decimal import Decimal

from django.apps import apps as django_apps
from django.test import TestCase
from rest_framework.test import APITestCase

from apps.artworks.models import Artwork
from apps.marketplace.models import Order, OrderItem
from apps.notifications.models import Notification, NotificationLog
from apps.payments.models import Transaction
from services.notification_inbox import build_inbox_items
from services.payment_service import PaymentService
from services.payout_service import PayoutService
from tests.factories import ArtistProfileFactory, ArtworkFactory, UserFactory


def paid_order(artwork, buyer=None, status=Order.Status.PAGADO):
    order = Order.objects.create(buyer=buyer or UserFactory(), total_amount=Decimal("100000.00"), status=status)
    item = OrderItem.objects.create(order=order, artwork=artwork, price=Decimal("100000.00"))
    return order, item


class OrderItemCopyTests(TestCase):
    def test_creating_an_item_copies_title_artist_name_and_seller(self):
        artwork = ArtworkFactory(title="Volcán Galeras")
        _, item = paid_order(artwork)

        self.assertEqual(item.artwork_title, "Volcán Galeras")
        self.assertEqual(item.artist_name, artwork.artist.artistic_name)
        self.assertEqual(item.seller_id, artwork.artist.user_id)

    def test_the_copy_does_not_change_when_the_artwork_is_edited_later(self):
        artwork = ArtworkFactory(title="Antes")
        _, item = paid_order(artwork)
        Artwork.objects.filter(pk=artwork.pk).update(title="Después")

        item.refresh_from_db()
        item.save()

        self.assertEqual(item.artwork_title, "Antes")

    def test_saving_with_update_fields_still_stores_the_copy(self):
        artwork = ArtworkFactory(title="Obra")
        order = Order.objects.create(buyer=UserFactory(), total_amount=Decimal("1.00"))
        item = OrderItem(order=order, artwork=artwork, price=Decimal("1.00"))
        item.save(force_insert=True)
        OrderItem.objects.filter(pk=item.pk).update(artwork_title="", artist_name="", seller=None)
        item.refresh_from_db()

        item.save(update_fields=["price"])

        item.refresh_from_db()
        self.assertEqual((item.artwork_title, item.seller_id), ("Obra", artwork.artist.user_id))

    def test_str_uses_the_copy_when_the_artwork_is_gone(self):
        _, item = paid_order(ArtworkFactory(title="Laguna"))
        Artwork.objects.all().delete()
        item.refresh_from_db()

        self.assertIn("Laguna", str(item))

    def test_the_migration_fills_the_copy_of_existing_orders(self):
        artwork = ArtworkFactory(title="Antigua")
        _, item = paid_order(artwork)
        OrderItem.objects.filter(pk=item.pk).update(artwork_title="", artist_name="", seller=None)
        migration = importlib.import_module("apps.marketplace.migrations.0006_copia_de_obra_en_la_orden")

        migration.copy_artwork_data(django_apps, None)

        item.refresh_from_db()
        self.assertEqual(
            (item.artwork_title, item.artist_name, item.seller_id),
            ("Antigua", artwork.artist.artistic_name, artwork.artist.user_id),
        )

    def test_the_migration_skips_items_whose_artwork_is_already_gone(self):
        _, item = paid_order(ArtworkFactory(title="Ya no está"))
        Artwork.objects.all().delete()
        migration = importlib.import_module("apps.marketplace.migrations.0006_copia_de_obra_en_la_orden")

        migration.copy_artwork_data(django_apps, None)

        item.refresh_from_db()
        self.assertEqual(item.artwork_title, "Ya no está")


class OrdersAfterDeletionTests(APITestCase):
    def setUp(self):
        self.buyer = UserFactory()
        self.artist = ArtistProfileFactory()
        self.artwork = ArtworkFactory(artist=self.artist, title="Carnaval", status=Artwork.Status.VENDIDA)
        self.order, self.item = paid_order(self.artwork, buyer=self.buyer)
        self.tx = Transaction.objects.create(
            order=self.order, amount=self.order.total_amount, currency="COP", status="APROBADO",
            wompi_response={"data": {"transaction": {"customer_email": self.buyer.email}}},
        )
        self.client.force_authenticate(user=self.buyer)

    def test_the_buyer_still_sees_the_order_with_the_copy_after_the_artwork_is_deleted(self):
        slug = self.artist.slug
        self.artwork.delete()

        r = self.client.get(f"/api/v1/marketplace/orders/{self.order.id}/")

        self.assertEqual(r.status_code, 200, r.data)
        item = r.data["items"][0]
        self.assertEqual(item["artwork"], None)
        self.assertEqual((item["artwork_title"], item["artist_name"]), ("Carnaval", self.artist.artistic_name))
        self.assertEqual((item["artwork_image_url"], item["artist_slug"]), ("", ""))
        self.assertNotEqual(slug, "")

    def test_the_orders_list_works_after_the_seller_deletes_the_account(self):
        self.artist.user.delete()

        r = self.client.get("/api/v1/marketplace/orders/")

        self.assertEqual(r.status_code, 200, r.data)
        self.assertEqual(r.data["results"][0]["items"][0]["artwork_title"], "Carnaval")

    def test_with_the_artwork_alive_the_item_shows_image_and_artist_slug(self):
        r = self.client.get(f"/api/v1/marketplace/orders/{self.order.id}/")

        self.assertEqual(r.data["items"][0]["artist_slug"], self.artist.slug)
        self.assertEqual(str(r.data["items"][0]["artwork"]), str(self.artwork.id))

    def test_the_seller_still_sees_the_sale_after_the_artwork_is_deleted(self):
        self.artwork.delete()
        self.client.force_authenticate(user=self.artist.user)

        r = self.client.get("/api/v1/marketplace/sales/")

        self.assertEqual(r.status_code, 200, r.data)
        self.assertEqual(r.data["results"][0]["items"][0]["artwork_title"], "Carnaval")

    def test_deleting_the_seller_account_keeps_the_order_the_payment_and_no_seller_data(self):
        self.artist.user.delete()

        self.item.refresh_from_db()
        self.assertEqual((self.item.seller, self.item.artwork), (None, None))
        self.assertTrue(Order.objects.filter(id=self.order.id).exists())
        self.assertTrue(Transaction.objects.filter(id=self.tx.id).exists())

    def test_the_sales_of_other_artists_are_not_shown(self):
        other = ArtistProfileFactory()
        self.client.force_authenticate(user=other.user)

        r = self.client.get("/api/v1/marketplace/sales/")

        self.assertEqual(r.data["results"], [])


class PendingOrdersOfDeletedArtworkTests(TestCase):
    def test_the_pending_order_is_cancelled_and_its_other_artworks_are_released(self):
        gone = ArtworkFactory(status=Artwork.Status.INACTIVA)
        other = ArtworkFactory(status=Artwork.Status.INACTIVA)
        order = Order.objects.create(buyer=UserFactory(), total_amount=Decimal("2.00"), status=Order.Status.PENDIENTE)
        OrderItem.objects.create(order=order, artwork=gone, price=Decimal("1.00"))
        OrderItem.objects.create(order=order, artwork=other, price=Decimal("1.00"))

        gone.delete()

        order.refresh_from_db()
        other.refresh_from_db()
        self.assertEqual(order.status, Order.Status.CANCELADO)
        self.assertEqual(other.status, Artwork.Status.DISPONIBLE)

    def test_a_paid_order_is_not_touched(self):
        artwork = ArtworkFactory(status=Artwork.Status.VENDIDA)
        order, _ = paid_order(artwork)

        artwork.delete()

        order.refresh_from_db()
        self.assertEqual(order.status, Order.Status.PAGADO)

    def test_other_artworks_that_are_not_reserved_keep_their_status(self):
        gone = ArtworkFactory(status=Artwork.Status.INACTIVA)
        sold = ArtworkFactory(status=Artwork.Status.VENDIDA)
        order = Order.objects.create(buyer=UserFactory(), total_amount=Decimal("2.00"), status=Order.Status.PENDIENTE)
        OrderItem.objects.create(order=order, artwork=gone, price=Decimal("1.00"))
        OrderItem.objects.create(order=order, artwork=sold, price=Decimal("1.00"))

        gone.delete()

        sold.refresh_from_db()
        self.assertEqual(sold.status, Artwork.Status.VENDIDA)

    def test_an_item_without_artwork_in_the_same_order_is_ignored(self):
        gone = ArtworkFactory(status=Artwork.Status.INACTIVA)
        order = Order.objects.create(buyer=UserFactory(), total_amount=Decimal("2.00"), status=Order.Status.PENDIENTE)
        OrderItem.objects.create(order=order, artwork=gone, price=Decimal("1.00"))
        orphan = OrderItem.objects.create(order=order, artwork=ArtworkFactory(), price=Decimal("1.00"))
        OrderItem.objects.filter(pk=orphan.pk).update(artwork=None)

        gone.delete()

        order.refresh_from_db()
        self.assertEqual(order.status, Order.Status.CANCELADO)


class SaleNotificationsWithoutSellerTests(TestCase):
    def test_an_item_without_seller_has_nobody_to_notify(self):
        artwork = ArtworkFactory(title="Sin vendedor")
        order, item = paid_order(artwork)
        artwork.artist.user.delete()
        item.refresh_from_db()

        PaymentService._notify_artists_of_sale(order, PayoutService.create_for_paid_order(order))
        inbox = build_inbox_items("PAYMENT_WEBHOOK", {"order_id": str(order.id), "status": "APROBADO"})

        self.assertFalse(NotificationLog.objects.filter(notification_type="ARTWORK_SOLD").exists())
        self.assertEqual([i.title for i in inbox], ["Pago confirmado"])
        self.assertFalse(Notification.objects.exists())

    def test_the_sale_email_and_inbox_use_the_copy_of_the_title(self):
        artwork = ArtworkFactory(title="Volcán")
        order, _ = paid_order(artwork)
        Artwork.objects.filter(pk=artwork.pk).update(title="Otro título")

        PaymentService._notify_artists_of_sale(order, PayoutService.create_for_paid_order(order))
        inbox = build_inbox_items("PAYMENT_WEBHOOK", {"order_id": str(order.id), "status": "APROBADO"})

        log = NotificationLog.objects.get(notification_type="ARTWORK_SOLD")
        self.assertEqual(log.payload["artworks"], ["Volcán"])
        self.assertIn("«Volcán»", inbox[1].body)
