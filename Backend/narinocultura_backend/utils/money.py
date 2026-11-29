"""Formato de dinero compartido por correos, bandeja y páginas públicas."""
from decimal import Decimal, InvalidOperation


def format_price(value) -> str:
    """"$410.000": sin espacio ni decimales. "COP" va aparte, solo donde haga falta. Vacío si no es un número."""
    try:
        amount = Decimal(str(value))
    except (InvalidOperation, TypeError):
        return ""
    return "$" + f"{amount:,.0f}".replace(",", ".")
