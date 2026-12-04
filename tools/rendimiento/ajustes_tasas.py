"""Como `ajustes_medicion`, pero con los límites de peticiones de producción (CP-009: fuerza bruta contra el login).

Uso, desde Backend/narinocultura_backend:
    PYTHONPATH=../../tools/rendimiento DJANGO_SETTINGS_MODULE=ajustes_tasas daphne -p 8001 config.asgi:application
"""
from ajustes_medicion import *  # noqa: F401,F403
from ajustes_medicion import REST_FRAMEWORK as _REST_E2E
from config.settings.base import REST_FRAMEWORK as _REST_PRODUCCION

REST_FRAMEWORK = {
    **_REST_E2E,
    "DEFAULT_THROTTLE_CLASSES": _REST_PRODUCCION["DEFAULT_THROTTLE_CLASSES"],
    "DEFAULT_THROTTLE_RATES": _REST_PRODUCCION["DEFAULT_THROTTLE_RATES"],
}
