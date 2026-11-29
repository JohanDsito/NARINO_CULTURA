"""Regla única de contraseña del producto (la web y la app muestran exactamente esta misma)."""
from django.core.exceptions import ValidationError

PASSWORD_RULE_MESSAGE = "La contraseña debe tener entre 8 y 128 caracteres e incluir mayúscula, minúscula y número."


class ProductPasswordValidator:
    """Entre 8 y 128 caracteres, con al menos una mayúscula, una minúscula y un número."""

    min_length = 8
    max_length = 128

    def validate(self, password, user=None):
        if (
            not self.min_length <= len(password) <= self.max_length
            or not any(c.isupper() for c in password)
            or not any(c.islower() for c in password)
            or not any(c.isdigit() for c in password)
        ):
            raise ValidationError(PASSWORD_RULE_MESSAGE, code="password_rule")

    def get_help_text(self):
        return PASSWORD_RULE_MESSAGE
