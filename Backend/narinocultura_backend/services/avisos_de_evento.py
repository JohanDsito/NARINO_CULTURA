"""Avisos a los inscritos cuando su evento cambia o se cancela (RF24, «y si…» de la revisión del 7-dic).

Cada inscrito recibe un aviso propio, en la bandeja y por correo, como el recordatorio (RF33). Un evento que ya
terminó no avisa a nadie: no hay a quién servirle la noticia.
"""

from __future__ import annotations

from django.utils import timezone

from apps.events.models import EventRegistration
from services.notification_service import NotificationService

# Lo que le importa a quien va a asistir: cuándo y dónde
CAMPOS_QUE_AVISAN = ("start_date", "end_date", "location")


def foto(event) -> dict:
    """Los datos del evento antes de editarlo, para saber después qué cambió."""
    return {campo: getattr(event, campo) for campo in CAMPOS_QUE_AVISAN}


def _payload(event, user) -> dict:
    return {
        "event_id": str(event.id),
        "event_title": event.title,
        "event_date": event.start_date.isoformat(),
        "event_location": event.location or "",
        "user_id": str(user.id),
        "user_email": user.email,
        "user_name": f"{user.first_name} {user.last_name}".strip() or user.email,
    }


def _inscritos(event):
    if not event.is_published or event.end_date < timezone.now():
        return []
    return [r.user for r in EventRegistration.objects.filter(event=event).select_related("user")]


def avisar_cambio(event, antes: dict) -> int:
    """Avisa a los inscritos si cambió la fecha o el lugar. Devuelve a cuántos se avisó."""
    if foto(event) == antes:
        return 0
    if event.start_date != antes["start_date"]:
        # Con la fecha nueva, el recordatorio vuelve a salir a su hora
        EventRegistration.objects.filter(event=event).update(reminder_sent_at=None)
    inscritos = _inscritos(event)
    for user in inscritos:
        NotificationService.send("EVENT_CHANGED", _payload(event, user), user=user)
    return len(inscritos)


def avisar_cancelacion(event) -> int:
    """Avisa a los inscritos antes de borrar el evento. Devuelve a cuántos se avisó."""
    inscritos = _inscritos(event)
    for user in inscritos:
        NotificationService.send("EVENT_CANCELLED", _payload(event, user), user=user)
    return len(inscritos)
