"""Restablecer la clave con el token del correo: lo comparten la API (JSON) y la página HTML de respaldo."""
from django.contrib.auth.password_validation import validate_password
from django.db import transaction

from apps.users.models import PasswordReset
from apps.users.sessions import revoke_all_sessions

# Lo ve la persona: para ella es un enlace o un código, nunca un «token» (docs/GLOSARIO.md, «Textos de la cuenta»)
INVALID_RESET_TOKEN_MESSAGE = "El enlace o el código no es válido o ya venció. Pide uno nuevo."


class InvalidResetTokenError(Exception):
    """El token no existe, ya se usó o venció."""


@transaction.atomic
def confirm_password_reset(token: str, new_password: str) -> None:
    """Cambia la clave y cierra todas las sesiones. Lanza InvalidResetTokenError o, si la clave no cumple los
    validadores (también el de similitud con los datos de la persona), django ValidationError; en ambos casos
    no se gasta el token."""
    reset = (
        PasswordReset.objects.select_related("user")
        .select_for_update(of=("self",))
        .filter(token=token, used=False)
        .first()
    )
    if not reset or not reset.is_valid():
        raise InvalidResetTokenError(INVALID_RESET_TOKEN_MESSAGE)
    user = reset.user
    validate_password(new_password, user=user)
    reset.used = True
    reset.save(update_fields=["used", "updated_at"])
    user.set_password(new_password)
    user.save(update_fields=["password", "updated_at"])
    revoke_all_sessions(user)
