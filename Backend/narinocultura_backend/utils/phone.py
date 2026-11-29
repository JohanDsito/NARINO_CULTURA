"""Teléfono opcional de la cuenta: solo dígitos, espacios, + y -, con entre 7 y 15 dígitos (máximo de E.164)."""
import re

from rest_framework import serializers

PHONE_MESSAGE = "Escribe un teléfono válido (7 a 15 dígitos)"
_PHONE_RE = re.compile(r"^[0-9 +\-]{7,25}$")


def validate_optional_phone(value: str) -> str:
    if value and not (_PHONE_RE.fullmatch(value) and 7 <= sum(c.isdigit() for c in value) <= 15):
        raise serializers.ValidationError(PHONE_MESSAGE)
    return value
