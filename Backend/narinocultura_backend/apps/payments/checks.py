from decimal import Decimal

from django.conf import settings
from django.core.checks import Error


def commission_in_range(app_configs, **kwargs):
    """`PLATFORM_COMMISSION_PERCENT` es un porcentaje: fuera de 0 a 100, la liquidación de un artista quedaría con un
    neto negativo o mayor que lo que pagó el comprador. Django no arranca con este error."""
    value = settings.PLATFORM_COMMISSION_PERCENT
    if Decimal("0") <= value <= Decimal("100"):
        return []
    return [
        Error(
            f"PLATFORM_COMMISSION_PERCENT vale {value}: debe estar entre 0 y 100.",
            id="payments.E001",
        )
    ]
