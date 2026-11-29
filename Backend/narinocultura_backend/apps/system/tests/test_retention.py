"""Plazos de conservación: registros 1 año, órdenes y pagos 10 años."""
from datetime import timedelta
from decimal import Decimal
from unittest.mock import patch

from celery.schedules import crontab
from django.conf import settings
from django.core.exceptions import ImproperlyConfigured
from django.test import TestCase
from django.utils import timezone

from apps.marketplace.models import Order, OrderItem
from apps.notifications.models import NotificationLog
from apps.payments.models import Transaction
from apps.system.models import ActivityLog
from apps.system.tasks import purge_expired_data
from services.retention_service import MIN_LOG_RETENTION_DAYS, MIN_ORDER_RETENTION_DAYS, RetentionService
from tests.factories import ArtworkFactory, UserFactory


def days_ago(days):
    return timezone.now() - timedelta(days=days)


def activity(created_at):
    log = ActivityLog.objects.create(action="x", entity_type="t", entity_id="1")
    ActivityLog.objects.filter(pk=log.pk).update(created_at=created_at)
    return log


def notification(created_at):
    log = NotificationLog.objects.create(notification_type="X", status=NotificationLog.Status.ENVIADO)
    NotificationLog.objects.filter(pk=log.pk).update(created_at=created_at)
    return log


def order(created_at):
    new = Order.objects.create(buyer=UserFactory(), total_amount=Decimal("10.00"), status=Order.Status.PAGADO)
    OrderItem.objects.create(order=new, artwork=ArtworkFactory(), price=Decimal("10.00"))
    Transaction.objects.create(order=new, amount=Decimal("10.00"), currency="COP", status="APROBADO")
    Order.objects.filter(pk=new.pk).update(created_at=created_at, updated_at=created_at)
    return new


class RetentionPeriodsTests(TestCase):
    def test_the_periods_are_one_year_for_logs_and_ten_years_for_orders(self):
        self.assertEqual((settings.LOG_RETENTION_DAYS, settings.ORDER_RETENTION_DAYS), (365, 3650))

    def test_logs_older_than_a_year_are_deleted_and_recent_ones_kept(self):
        old_activity, new_activity = activity(days_ago(366)), activity(days_ago(364))
        old_notification, new_notification = notification(days_ago(400)), notification(days_ago(10))

        result = RetentionService.purge_expired()

        self.assertEqual((result["activity_logs"], result["notification_logs"]), (1, 1))
        self.assertEqual(list(ActivityLog.objects.values_list("pk", flat=True)), [new_activity.pk])
        self.assertEqual(list(NotificationLog.objects.values_list("pk", flat=True)), [new_notification.pk])
        self.assertNotIn(old_activity.pk, ActivityLog.objects.values_list("pk", flat=True))
        self.assertNotIn(old_notification.pk, NotificationLog.objects.values_list("pk", flat=True))

    def test_orders_older_than_ten_years_go_with_their_items_and_payments(self):
        old, recent, borderline = order(days_ago(3651)), order(days_ago(400)), order(days_ago(3649))

        result = RetentionService.purge_expired()

        self.assertEqual(result["orders"], 1)
        self.assertEqual(set(Order.objects.values_list("pk", flat=True)), {recent.pk, borderline.pk})
        self.assertFalse(OrderItem.objects.filter(order=old).exists())
        self.assertFalse(Transaction.objects.filter(order=old).exists())
        self.assertTrue(Transaction.objects.filter(order=recent).exists())

    def test_an_old_order_that_changed_recently_is_not_purged(self):
        refunded = order(days_ago(4000))
        Order.objects.filter(pk=refunded.pk).update(updated_at=days_ago(30))

        result = RetentionService.purge_expired()

        self.assertEqual(result["orders"], 0)
        self.assertTrue(Order.objects.filter(pk=refunded.pk).exists())

    def test_a_retention_below_the_minimum_is_a_configuration_error_and_deletes_nothing(self):
        activity(days_ago(500))
        order(days_ago(4000))

        for name in ("LOG_RETENTION_DAYS", "ORDER_RETENTION_DAYS"):
            for value in (0, -1):
                with self.subTest(name=name, value=value), self.settings(**{name: value}):
                    with self.assertRaisesMessage(ImproperlyConfigured, name):
                        RetentionService.purge_expired()

        self.assertEqual((ActivityLog.objects.count(), Order.objects.count()), (1, 1))

    def test_the_minimums_themselves_are_accepted(self):
        with self.settings(LOG_RETENTION_DAYS=MIN_LOG_RETENTION_DAYS, ORDER_RETENTION_DAYS=MIN_ORDER_RETENTION_DAYS):
            self.assertEqual(RetentionService.purge_expired(), {"activity_logs": 0, "notification_logs": 0, "orders": 0})

    def test_a_large_purge_is_deleted_in_batches(self):
        for _ in range(5):
            activity(days_ago(500))

        with patch("services.retention_service.BATCH_SIZE", 2):
            result = RetentionService.purge_expired()

        self.assertEqual(result["activity_logs"], 5)
        self.assertEqual(ActivityLog.objects.count(), 0)

    def test_without_expired_data_nothing_is_deleted_and_nothing_is_logged(self):
        activity(days_ago(5))

        with self.assertNoLogs("services.retention", level="INFO"):
            result = RetentionService.purge_expired()

        self.assertEqual(result, {"activity_logs": 0, "notification_logs": 0, "orders": 0})

    def test_what_is_deleted_is_reported_in_the_log(self):
        activity(days_ago(500))

        with self.assertLogs("services.retention", level="INFO") as logs:
            RetentionService.purge_expired()

        self.assertIn("'activity_logs': 1", logs.output[0])


class RetentionTaskTests(TestCase):
    def test_the_celery_task_runs_the_purge(self):
        activity(days_ago(500))

        self.assertEqual(purge_expired_data()["activity_logs"], 1)

    def test_celery_beat_schedules_it_at_a_fixed_time(self):
        entry = settings.CELERY_BEAT_SCHEDULE["purge-expired-data"]

        self.assertEqual(entry["task"], "apps.system.tasks.purge_expired_data")
        # A una hora fija: el calendario de Beat se pierde en cada despliegue y un intervalo de 24 h nunca correría
        self.assertIsInstance(entry["schedule"], crontab)
        self.assertEqual((entry["schedule"].hour, entry["schedule"].minute), ({3}, {30}))
