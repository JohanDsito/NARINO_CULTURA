from celery import shared_task


@shared_task(ignore_result=True)
def send_profile_reminders():
    """RF40: recuerda a los artistas sin actividad reciente que actualicen su perfil."""
    from services.profile_reminders import send_profile_reminders as send

    return send()
