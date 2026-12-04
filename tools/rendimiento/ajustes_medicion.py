"""Ajustes para medir las escrituras de la API en local (RNF07, CP-003, CP-006 y CP-012 a CP-015).

Son los de e2e (aislados de todo servicio externo y que se niegan a arrancar contra producción) con dos cambios:
- Argon2 para las contraseñas, como producción: e2e usa MD5 para que las pruebas vayan rápido, pero así el login
  mediría un hash que producción no usa. MD5 queda al final de la lista solo para verificar las contraseñas que deja
  `seed_demo` (con los ajustes de e2e): el primer login de cada cuenta las pasa a Argon2;
- sin límites de peticiones, para medir la API y no el limitador.

Uso, desde Backend/narinocultura_backend:
    PYTHONPATH=../../tools/rendimiento DJANGO_SETTINGS_MODULE=ajustes_medicion daphne -p 8000 config.asgi:application
"""
from config.settings.base import PASSWORD_HASHERS as _HASHERS_PRODUCCION
from config.settings.e2e import *  # noqa: F401,F403

PASSWORD_HASHERS = [*_HASHERS_PRODUCCION, "django.contrib.auth.hashers.MD5PasswordHasher"]
