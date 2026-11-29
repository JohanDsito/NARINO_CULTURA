from django.db import transaction
from django.utils import timezone
from rest_framework_simplejwt.token_blacklist.models import BlacklistedToken, OutstandingToken

from apps.users.models import User


def revoke_all_sessions(user) -> None:
    """Pone en la lista negra todos los refresh vigentes de la persona: quien tuviera la clave vieja pierde la sesión.

    Bloquea la fila del usuario para ordenarse con una rotación simultánea de refresh. Los access ya emitidos
    siguen valiendo hasta ACCESS_TOKEN_LIFETIME (30 min por defecto)."""
    with transaction.atomic():
        User.objects.select_for_update().get(pk=user.pk)
        BlacklistedToken.objects.bulk_create(
            [
                BlacklistedToken(token=token)
                for token in OutstandingToken.objects.filter(
                    user=user, blacklistedtoken=None, expires_at__gt=timezone.now()
                )
            ],
            ignore_conflicts=True,
        )
