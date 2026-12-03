from __future__ import annotations

import logging

from django.db import transaction
from django.db.models import Q

from apps.notifications.models import Notification, NotificationLog
from services.email_service import EmailService
from services.notification_emails import build_notification_email
from services.notification_inbox import build_inbox_items

logger = logging.getLogger("services.notifications")


class NotificationDeliveryError(Exception):
    """El proveedor de correo no aceptó el envío: la tarea lo reintenta."""


class NotificationService:
    @staticmethod
    def send(notification_type: str, payload: dict, user=None) -> NotificationLog:
        """Registra la notificación, la deja en la bandeja de sus destinatarios y encola su envío
        por correo cuando la transacción se confirma.

        Nunca hace llamadas HTTP dentro de la transacción del llamador (pujas, pagos): si la
        operación se revierte, el registro también se revierte y no se envía nada."""
        from apps.notifications.tasks import deliver_notification, send_push
        from services.push_service import PushService

        log = NotificationLog.objects.create(
            user=user if getattr(user, "is_authenticated", False) else None,
            notification_type=notification_type,
            payload=payload,
            status=NotificationLog.Status.PENDIENTE,
        )
        # La bandeja se escribe en la misma transacción: si la operación se revierte, desaparece
        bandeja = Notification.objects.bulk_create(
            [
                Notification(
                    recipient_id=item.recipient_id,
                    notification_type=notification_type,
                    title=item.title,
                    body=item.body,
                    data=item.data,
                )
                for item in build_inbox_items(notification_type, payload)
            ],
            batch_size=500,
        )
        log_id = str(log.id)
        transaction.on_commit(lambda: NotificationService._enqueue(deliver_notification, log_id))
        if bandeja and PushService.enabled():
            ids = [str(n.id) for n in bandeja]
            transaction.on_commit(lambda: NotificationService._enqueue(send_push, ids))
        return log

    # Roles de la persona dentro de la carga de un registro: cada uno guarda `<rol>_email` y `<rol>_name`
    PAYLOAD_PERSON_ROLES = ("seller", "winner", "buyer", "user", "artist")

    @staticmethod
    def scrub_person(email: str) -> int:
        """Quita de los registros de notificaciones el correo y el nombre de la persona que elimina su cuenta
        (el registro técnico se conserva sin ellos). Devuelve cuántos registros se modificaron."""
        roles = NotificationService.PAYLOAD_PERSON_ROLES
        query = Q()
        for role in roles:
            query |= Q(**{f"payload__{role}_email__iexact": email})
        scrubbed = 0
        for log in NotificationLog.objects.filter(query):
            for role in roles:
                if str(log.payload.get(f"{role}_email", "")).casefold() == email.casefold():
                    log.payload.pop(f"{role}_email")
                    log.payload.pop(f"{role}_name", None)
            log.save(update_fields=["payload", "updated_at"])
            scrubbed += 1
        return scrubbed

    @staticmethod
    def _enqueue(task, log_id) -> None:
        # Corre después del commit: un fallo al encolar (p. ej. Redis caído) no puede convertir
        # en error una operación que ya se guardó. El registro queda PENDIENTE para revisarlo.
        try:
            task.delay(log_id)
        except Exception:
            logger.exception("No se pudo encolar la notificación %s", log_id)

    @staticmethod
    def deliver(log_id: str) -> None:
        """Un intento de envío. Lanza NotificationDeliveryError si vale la pena reintentar."""
        log = NotificationLog.objects.select_related("user").filter(id=log_id).first()
        if not log or log.status != NotificationLog.Status.PENDIENTE:
            return

        email = build_notification_email(log)
        if email is None:
            # Tipo sin correo (p. ej. AUCTION_BID): solo queda en el historial de la plataforma
            NotificationService._set_status(log, NotificationLog.Status.SIN_CORREO)
            return

        result = EmailService.send_template(
            to=email.to, subject=email.subject, template=email.template, context=email.context
        )
        if not result.ok:
            raise NotificationDeliveryError(result.error_message or "envío fallido")
        NotificationService._set_status(log, NotificationLog.Status.ENVIADO)

    @staticmethod
    def mark_failed(log_id: str) -> None:
        log = NotificationLog.objects.filter(id=log_id, status=NotificationLog.Status.PENDIENTE).first()
        if log:
            NotificationService._set_status(log, NotificationLog.Status.FALLIDO)

    @staticmethod
    def _set_status(log: NotificationLog, status: str) -> None:
        log.status = status
        log.save(update_fields=["status", "updated_at"])
