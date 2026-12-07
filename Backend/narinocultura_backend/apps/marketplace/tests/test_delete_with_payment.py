"""Borrar una obra (o la cuenta de su artista) mientras alguien la está pagando.

Con un pago iniciado no se cancela la orden: si Wompi lo aprobara después, el cobro quedaría hecho sin obra ni
reembolso. Sin pago iniciado la orden sí se cancela y la obra se elimina."""
from datetime import timedelta
from decimal import Decimal
from unittest.mock import patch

from django.db.models import QuerySet
from django.test import TestCase, override_settings
from django.utils import timezone
from rest_framework.test import APITestCase

from apps.administration.models import AuditLog
from apps.artworks.models import Artwork
from apps.marketplace.models import Order, OrderItem
from apps.payments.models import Transaction
from apps.users.models import User
from services.auction_service import AuctionService
from services.marketplace_service import MarketplaceService
from services.payment_service import PaymentService
from tests.envios import con_entrega
from tests.factories import AdminUserFactory, ArtistProfileFactory, ArtworkFactory, UserFactory
from tests.wompi import signed_wompi_event

PASSWORD = "Test1234!"
ARTWORK_DELETE = "/api/v1/artworks/{id}/delete/"
MODERATE_DELETE = "/api/v1/admin/artworks/{id}/moderate/"
USER_DELETE = "/api/v1/admin/users/{id}/"
ACCOUNT_DELETE = "/api/v1/auth/delete-account/"


def pending_order(artwork, *, paying=False, order_type=Order.Type.COMPRA_DIRECTA):
    order = Order.objects.create(
        buyer=UserFactory(),
        total_amount=Decimal("100000.00"),
        status=Order.Status.PENDIENTE,
        order_type=order_type,
        payment_due_at=timezone.now() - timedelta(hours=1),
    )
    OrderItem.objects.create(order=order, artwork=artwork, price=Decimal("100000.00"))
    if paying:
        Transaction.objects.create(order=order, amount=order.total_amount, currency="COP", status="PENDIENTE")
    return order


def wompi(order, status):
    return signed_wompi_event(
        {
            "id": "wompi-1",
            "status": status,
            "reference": str(order.id),
            "amount_in_cents": 10000000,
            "currency": "COP",
            "payment_method_type": "CARD",
        }
    )


class DeleteWhilePayingTests(APITestCase):
    def setUp(self):
        self.profile = ArtistProfileFactory()
        self.artwork = ArtworkFactory(artist=self.profile, status=Artwork.Status.INACTIVA)
        self.admin = AdminUserFactory()

    def assert_blocked(self, response, order):
        self.assertEqual(response.status_code, 409, response.data)
        self.assertEqual(response.data["detail"].code, "payment_in_progress")
        self.assertIn("pago en curso", str(response.data["detail"]))
        self.assertIn("unas horas", str(response.data["detail"]))
        order.refresh_from_db()
        self.assertEqual(order.status, Order.Status.PENDIENTE)
        self.assertTrue(Artwork.objects.filter(id=self.artwork.id).exists())
        # El registro de auditoría del borrado se deshace con él: no queda «eliminó» de una obra que sigue ahí
        self.assertFalse(AuditLog.objects.exists())

    def test_admin_delete_of_an_artwork_being_paid_is_a_temporary_409(self):
        order = pending_order(self.artwork, paying=True)
        self.client.force_authenticate(user=self.admin)

        r = self.client.delete(ARTWORK_DELETE.format(id=self.artwork.id))

        self.assert_blocked(r, order)

    def test_moderation_delete_of_an_artwork_being_paid_is_a_temporary_409(self):
        order = pending_order(self.artwork, paying=True)
        self.client.force_authenticate(user=self.admin)

        r = self.client.delete(MODERATE_DELETE.format(id=self.artwork.id))

        self.assert_blocked(r, order)

    def test_deleting_the_account_of_an_artist_whose_artwork_is_being_paid_is_a_temporary_409(self):
        order = pending_order(self.artwork, paying=True)
        self.client.force_authenticate(user=self.profile.user)

        r = self.client.delete(ACCOUNT_DELETE, {"password": PASSWORD}, format="json")

        # V-0037 (H): el pago en curso va en la lista de lo pendiente, antes de intentar el borrado
        self.assertEqual(r.status_code, 409)
        self.assertEqual(r.data["code"], "pending_items")
        self.assertEqual(r.data["pending"], [
            "Hay 1 pago en curso: espera a que Wompi lo confirme o lo rechace antes de eliminar tu cuenta."
        ])
        self.assertTrue(User.objects.filter(id=self.profile.user_id).exists())
        order.refresh_from_db()
        self.assertEqual(order.status, Order.Status.PENDIENTE)

    def test_a_payment_that_starts_after_the_review_still_stops_the_deletion(self):
        # La señal sigue de respaldo: si el pago se abre entre la revisión de lo pendiente y el borrado
        order = pending_order(self.artwork, paying=True)
        self.client.force_authenticate(user=self.profile.user)

        with patch("apps.users.views.pendientes", return_value=[]):
            r = self.client.delete(ACCOUNT_DELETE, {"password": PASSWORD}, format="json")

        self.assertEqual(r.status_code, 409)
        self.assertEqual(r.data["code"], "payment_in_progress")
        self.assertIn("pago en curso", r.data["detail"])
        self.assertTrue(User.objects.filter(id=self.profile.user_id).exists())
        order.refresh_from_db()
        self.assertEqual(order.status, Order.Status.PENDIENTE)

    def test_the_admin_deleting_the_user_cascades_into_the_same_409(self):
        order = pending_order(self.artwork, paying=True)
        self.client.force_authenticate(user=self.admin)

        r = self.client.delete(USER_DELETE.format(id=self.profile.user_id))

        self.assertEqual(r.status_code, 409, r.data)
        self.assertTrue(User.objects.filter(id=self.profile.user_id).exists())
        order.refresh_from_db()
        self.assertEqual(order.status, Order.Status.PENDIENTE)

    def test_a_failed_attempt_leaves_every_other_order_untouched(self):
        paying = pending_order(self.artwork, paying=True)
        other = ArtworkFactory(artist=self.profile, status=Artwork.Status.INACTIVA)
        unpaid = pending_order(other)
        self.client.force_authenticate(user=self.profile.user)

        self.client.delete(ACCOUNT_DELETE, {"password": PASSWORD}, format="json")

        for order in (paying, unpaid):
            order.refresh_from_db()
            self.assertEqual(order.status, Order.Status.PENDIENTE)
        self.assertEqual(Artwork.objects.filter(artist=self.profile).count(), 2)

    def test_without_a_started_payment_the_order_is_cancelled_and_the_artwork_deleted(self):
        order = pending_order(self.artwork)
        self.client.force_authenticate(user=self.admin)

        for url in (ARTWORK_DELETE, MODERATE_DELETE):
            other = ArtworkFactory(artist=self.profile, status=Artwork.Status.INACTIVA)
            other_order = pending_order(other)
            self.assertEqual(self.client.delete(url.format(id=other.id)).status_code, 204)
            other_order.refresh_from_db()
            self.assertEqual(other_order.status, Order.Status.CANCELADO)
        order.refresh_from_db()
        self.assertEqual(order.status, Order.Status.PENDIENTE)

    def test_deleting_the_account_without_a_started_payment_cancels_the_orders(self):
        order = pending_order(self.artwork)
        self.client.force_authenticate(user=self.profile.user)

        r = self.client.delete(ACCOUNT_DELETE, {"password": PASSWORD}, format="json")

        self.assertEqual(r.status_code, 204)
        order.refresh_from_db()
        self.assertEqual(order.status, Order.Status.CANCELADO)
        self.assertFalse(User.objects.filter(id=self.profile.user_id).exists())

    def test_a_payment_already_resolved_does_not_block_the_deletion(self):
        order = pending_order(self.artwork)
        Transaction.objects.create(order=order, amount=order.total_amount, currency="COP", status="RECHAZADO")
        self.client.force_authenticate(user=self.admin)

        self.assertEqual(self.client.delete(ARTWORK_DELETE.format(id=self.artwork.id)).status_code, 204)

    def test_a_payment_in_progress_for_another_artwork_does_not_block_this_one(self):
        pending_order(ArtworkFactory(status=Artwork.Status.INACTIVA), paying=True)
        self.client.force_authenticate(user=self.admin)

        self.assertEqual(self.client.delete(ARTWORK_DELETE.format(id=self.artwork.id)).status_code, 204)


class WebhookAfterCancellationTests(TestCase):
    def test_an_approved_payment_that_arrives_after_a_cancellation_is_left_to_refund(self):
        artwork = ArtworkFactory(status=Artwork.Status.INACTIVA)
        order = pending_order(artwork)
        artwork.delete()
        order.refresh_from_db()
        self.assertEqual(order.status, Order.Status.CANCELADO)

        with self.assertLogs("apps.payments", level="WARNING") as logs:
            changed = PaymentService.process_wompi_webhook(payload=wompi(order, "APPROVED"))

        self.assertFalse(changed)
        order.refresh_from_db()
        self.assertEqual(order.status, Order.Status.CANCELADO)
        # El cobro no paga la orden: queda por reembolsar y la administración recibe el aviso (#S1)
        tx = Transaction.objects.get(order=order)
        self.assertEqual((tx.status, tx.refund_reason), ("POR_REEMBOLSAR", "FUERA_DE_PLAZO"))
        self.assertIn("queda por reembolsar", logs.output[0])


class PendingOrderWithoutArtworkTests(TestCase):
    """Una orden por pagar cuya obra quedó en NULL no puede romper los flujos de pago ni de vencimiento."""

    def order_without_artwork(self, **kwargs):
        order = pending_order(ArtworkFactory(status=Artwork.Status.INACTIVA), **kwargs)
        OrderItem.objects.filter(order=order).update(artwork=None)
        return order

    def test_an_approved_payment_marks_the_order_paid(self):
        order = self.order_without_artwork()

        self.assertTrue(PaymentService.process_wompi_webhook(payload=wompi(order, "APPROVED")))

        order.refresh_from_db()
        self.assertEqual(order.status, Order.Status.PAGADO)

    def test_a_declined_payment_cancels_the_order(self):
        order = self.order_without_artwork()

        self.assertTrue(PaymentService.process_wompi_webhook(payload=wompi(order, "DECLINED")))

        order.refresh_from_db()
        self.assertEqual(order.status, Order.Status.CANCELADO)

    def test_an_expired_direct_order_is_cancelled(self):
        order = self.order_without_artwork()

        self.assertEqual(MarketplaceService.expire_unpaid_direct_orders(), 1)

        order.refresh_from_db()
        self.assertEqual(order.status, Order.Status.CANCELADO)

    def test_an_expired_auction_order_is_cancelled(self):
        order = self.order_without_artwork(order_type=Order.Type.SUBASTA)

        self.assertEqual(AuctionService.expire_unpaid_orders(), 1)

        order.refresh_from_db()
        self.assertEqual(order.status, Order.Status.CANCELADO)

class LockOrderTests(TestCase):
    """Cancelar por borrado e iniciar un pago se serializan por el bloqueo de la orden.

    SQLite no tiene bloqueos de fila ni hilos reales aquí, así que se prueba el orden de las operaciones: el
    borrado bloquea las órdenes ANTES de mirar si hay pagos, e initiate_payment bloquea la misma orden ANTES de
    crear su transacción. Con ese orden, o el pago ya existe cuando el borrado lo revisa, o la orden queda
    cancelada y initiate_payment la rechaza."""

    def record(self):
        calls = []
        original_lock = QuerySet.select_for_update
        original_filter = QuerySet.filter
        original_create = QuerySet.create

        def lock(qs, *args, **kwargs):
            calls.append(f"lock:{qs.model.__name__}")
            return original_lock(qs, *args, **kwargs)

        def filter_(qs, *args, **kwargs):
            if qs.model is Transaction and "order__in" in kwargs:
                calls.append("check-payments")
            return original_filter(qs, *args, **kwargs)

        def create(qs, **kwargs):
            if qs.model is Transaction:
                calls.append("create-payment")
            return original_create(qs, **kwargs)

        return calls, (
            patch.object(QuerySet, "select_for_update", lock),
            patch.object(QuerySet, "filter", filter_),
            patch.object(QuerySet, "create", create),
        )

    def test_deleting_locks_the_orders_before_checking_the_payments(self):
        artwork = ArtworkFactory(status=Artwork.Status.INACTIVA)
        pending_order(artwork)
        calls, patches = self.record()

        with patches[0], patches[1], patches[2]:
            MarketplaceService.cancel_pending_orders_for_artwork(artwork)

        self.assertEqual(calls, ["lock:Order", "check-payments"])

    @override_settings(WOMPI_INTEGRITY_KEY="integridad", WOMPI_PUBLIC_KEY="publica")
    def test_initiating_a_payment_locks_the_order_before_creating_the_transaction(self):
        artwork = ArtworkFactory(status=Artwork.Status.INACTIVA)
        order = con_entrega(pending_order(artwork))
        Order.objects.filter(pk=order.pk).update(payment_due_at=timezone.now() + timedelta(hours=1))
        calls, patches = self.record()

        with patches[0], patches[1], patches[2]:
            PaymentService.initiate_payment(user=order.buyer, order_id=order.id)

        self.assertLess(calls.index("lock:Order"), calls.index("create-payment"))

    @override_settings(WOMPI_INTEGRITY_KEY="integridad", WOMPI_PUBLIC_KEY="publica")
    def test_a_payment_cannot_be_started_on_an_order_cancelled_by_the_deletion(self):
        artwork = ArtworkFactory(status=Artwork.Status.INACTIVA)
        order = pending_order(artwork)
        Order.objects.filter(pk=order.pk).update(payment_due_at=timezone.now() + timedelta(hours=1))
        artwork.delete()

        with self.assertRaisesMessage(ValueError, "PENDIENTE"):
            PaymentService.initiate_payment(user=order.buyer, order_id=order.id)

        self.assertFalse(Transaction.objects.filter(order=order).exists())
