from celery import shared_task
from django.core.management import call_command


@shared_task(ignore_result=True)
def flush_expired_tokens():
    """Borra de la lista de refresh tokens los ya vencidos (`flushexpiredtokens` de simplejwt). Diaria."""
    call_command("flushexpiredtokens")
