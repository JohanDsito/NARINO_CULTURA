"""Regla única de contraseña del producto (la web y la app muestran exactamente esta misma).

Sigue NIST SP 800-63B: solo longitud, sin exigir mayúsculas, minúsculas ni números. Con los validadores de
Django (similitud con los datos de la cuenta, claves comunes y solo numéricas) forma toda la política."""
from django.core.exceptions import ValidationError

PASSWORD_RULE_MESSAGE = "La contraseña debe tener entre 8 y 128 caracteres."


class ProductPasswordValidator:
    min_length = 8
    max_length = 128

    def validate(self, password, user=None):
        if not self.min_length <= len(password) <= self.max_length:
            raise ValidationError(PASSWORD_RULE_MESSAGE, code="password_length")

    def get_help_text(self):
        return PASSWORD_RULE_MESSAGE
