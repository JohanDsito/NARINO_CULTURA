"""Plazos de conservación que promete la política de privacidad."""
import logging
from datetime import timedelta

from django.conf import settings
from django.core.exceptions import ImproperlyConfigured
from django.utils import timezone

from apps.marketplace.models import Order
from apps.notifications.models import NotificationLog
from apps.system.models import ActivityLog

logger = logging.getLogger("services.retention")

BATCH_SIZE = 1000

# Mínimos: un valor de 0 (o negativo) por error de configuración borraría todo de golpe. Las órdenes no se pueden
# purgar antes de 10 años (deber de conservación contable); los registros, antes de 30 días.
MIN_LOG_RETENTION_DAYS = 30
MIN_ORDER_RETENTION_DAYS = 3650


def _retention_days(name: str, minimum: int) -> int:
    days = getattr(settings, name)
    if days < minimum:
        raise ImproperlyConfigured(f"{name}={days} es menor que el mínimo permitido ({minimum} días): no se purga nada.")
    return days


def _delete_older_than(queryset, field: str, cutoff) -> int:
    """Borra por lotes lo que tenga `field` anterior a `cutoff` (así una purga grande no carga todo en memoria)."""
    model = queryset.model
    deleted = 0
    while True:
        ids = list(queryset.filter(**{f"{field}__lt": cutoff}).values_list("pk", flat=True)[:BATCH_SIZE])
        if not ids:
            return deleted
        model.objects.filter(pk__in=ids).delete()
        deleted += len(ids)


class RetentionService:
    @staticmethod
    def purge_expired() -> dict:
        """Borra los registros de seguridad y de notificaciones de más de LOG_RETENTION_DAYS (1 año) y las
        órdenes, con sus pagos, cuya última modificación tenga más de ORDER_RETENTION_DAYS (10 años). Una orden
        se mide por `updated_at` (su último cambio: pago, cancelación o reembolso), no por cuándo se creó.
        Devuelve cuántos borró de cada tipo. Con un plazo por debajo del mínimo no borra nada."""
        log_days = _retention_days("LOG_RETENTION_DAYS", MIN_LOG_RETENTION_DAYS)
        order_days = _retention_days("ORDER_RETENTION_DAYS", MIN_ORDER_RETENTION_DAYS)
        now = timezone.now()
        log_cutoff = now - timedelta(days=log_days)
        result = {
            "activity_logs": _delete_older_than(ActivityLog.objects.all(), "created_at", log_cutoff),
            "notification_logs": _delete_older_than(NotificationLog.objects.all(), "created_at", log_cutoff),
            "orders": _delete_older_than(Order.objects.all(), "updated_at", now - timedelta(days=order_days)),
        }
        if any(result.values()):
            logger.info("Purga por plazo de conservación: %s", result)
        return result
