import logging

from celery import shared_task
from django.core.management import call_command

from apps.users.models import EmailVerification
from services.email_service import EmailService

logger = logging.getLogger(__name__)


@shared_task(ignore_result=True)
def flush_expired_tokens():
    """Borra de la lista de refresh tokens los ya vencidos (`flushexpiredtokens` de simplejwt). Diaria."""
    call_command("flushexpiredtokens")


@shared_task(bind=True, max_retries=3, ignore_result=True)
def send_verification_email(self, verification_id):
    """Envía el enlace de verificación. Corre después del registro (o del reenvío) para que un fallo pasajero del
    proveedor de correo no le muestre un error a quien se registra; reintenta a los 30 s, 60 s y 120 s."""
    verification = EmailVerification.objects.select_related("user").filter(id=verification_id, used=False).first()
    # Un enlace ya usado o reemplazado por uno nuevo no se envía
    if not verification or verification.user.is_verified:
        return
    user = verification.user
    result = EmailService.send_verification_email(user.email, verification.token, user.first_name)
    if result.ok:
        return
    if self.request.retries < self.max_retries:
        logger.warning("Reintento del correo de verificación de %s: %s", user.email, result.error_message)
        raise self.retry(countdown=30 * 2 ** self.request.retries)
    logger.error(
        "Correo de verificación de %s no enviado tras %d reintentos: %s", user.email, self.max_retries,
        result.error_message,
    )
