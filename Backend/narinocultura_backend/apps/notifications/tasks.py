import logging

from celery import shared_task

logger = logging.getLogger("apps.notifications")


@shared_task(bind=True, max_retries=3, ignore_result=True)
def deliver_notification(self, log_id):
    """Envía por correo una notificación de negocio. Reintenta los fallos a los 30 s, 60 s y 120 s."""
    from services.notification_service import NotificationDeliveryError, NotificationService

    try:
        NotificationService.deliver(log_id)
    except NotificationDeliveryError as exc:
        if self.request.retries < self.max_retries:
            raise self.retry(exc=exc, countdown=30 * 2 ** self.request.retries) from exc
        logger.error("Notificación %s no entregada tras %d reintentos: %s", log_id, self.max_retries, exc)
        NotificationService.mark_failed(log_id)


@shared_task(ignore_result=True)
def send_push(notification_ids):
    """Lleva al celular cada aviso de la bandeja recién creado. Sin reintentos: un push perdido sigue en la bandeja."""
    from apps.notifications.models import Notification
    from services.push_service import PushService

    for notification in Notification.objects.filter(id__in=notification_ids):
        # El id es un UUID: va como texto (json.dumps no sabe serializarlo y el push fallaba entero)
        data = {**notification.data, "notification_id": str(notification.id), "type": notification.notification_type}
        PushService.send_to_user(notification.recipient_id, notification.title, notification.body, data)
