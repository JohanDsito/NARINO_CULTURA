"""Recordatorios para mantener el perfil activo (RF40).

Celery Beat ejecuta `send_profile_reminders` una vez al día. Un artista con la cuenta activa recibe un recordatorio,
en la bandeja y por correo, cuando lleva `PROFILE_REMINDER_DAYS` días sin actualizar su perfil ni publicar o editar
obras o elementos de su portafolio. Después espera otro tanto antes del siguiente, aunque siga sin actividad.
"""

from __future__ import annotations

import logging
from datetime import timedelta

from django.conf import settings
from django.db import transaction
from django.db.models import Max, Q
from django.utils import timezone

from apps.artists.models import ArtistProfile
from services.notification_service import NotificationService

logger = logging.getLogger("apps.artists")


def due_profiles(now=None):
    """Perfiles sin actividad en el plazo y sin un recordatorio dentro del mismo plazo."""
    now = now or timezone.now()
    cutoff = now - timedelta(days=settings.PROFILE_REMINDER_DAYS)
    return (
        ArtistProfile.objects.filter(user__is_active=True, updated_at__lt=cutoff)
        .filter(Q(last_reminder_at__isnull=True) | Q(last_reminder_at__lt=cutoff))
        .annotate(last_artwork=Max("artworks__updated_at"), last_item=Max("portfolio_items__updated_at"))
        # Sin obras o sin portafolio el máximo es NULL: se acepta explícitamente (un exclude lo descartaría en SQL)
        .filter(Q(last_artwork__isnull=True) | Q(last_artwork__lt=cutoff))
        .filter(Q(last_item__isnull=True) | Q(last_item__lt=cutoff))
        .select_related("user")
    )


def send_profile_reminders(now=None) -> int:
    """Envía los recordatorios pendientes y devuelve cuántos se enviaron."""
    now = now or timezone.now()
    cutoff = now - timedelta(days=settings.PROFILE_REMINDER_DAYS)
    sent = 0
    for profile in due_profiles(now):
        with transaction.atomic():
            # Actualización condicional: si otro worker ya reclamó el perfil, no actualiza nada y no se envía.
            # update() no toca updated_at, así que el recordatorio no cuenta como actividad del artista.
            claimed = (
                ArtistProfile.objects.filter(pk=profile.pk)
                .filter(Q(last_reminder_at__isnull=True) | Q(last_reminder_at__lt=cutoff))
                .update(last_reminder_at=now)
            )
            if not claimed:
                continue
            user = profile.user
            NotificationService.send(
                "PROFILE_REMINDER",
                {
                    "artist_id": str(profile.id),
                    "artistic_name": profile.artistic_name,
                    "days": settings.PROFILE_REMINDER_DAYS,
                    "user_id": str(user.id),
                    "user_email": user.email,
                    "user_name": f"{user.first_name} {user.last_name}".strip() or user.email,
                },
                user=user,
            )
        sent += 1
    if sent:
        logger.info("Recordatorios de perfil enviados: %d", sent)
    return sent
