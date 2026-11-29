"""Teléfono opcional de la cuenta: entre 7 y 20 caracteres, solo dígitos, espacios, + y -."""
import re

from rest_framework import serializers

PHONE_MESSAGE = "Escribe un teléfono válido (7 a 20 dígitos)"
_PHONE_RE = re.compile(r"^[0-9 +\-]{7,20}$")


def validate_optional_phone(value: str) -> str:
    if value and not _PHONE_RE.fullmatch(value):
        raise serializers.ValidationError(PHONE_MESSAGE)
    return value
