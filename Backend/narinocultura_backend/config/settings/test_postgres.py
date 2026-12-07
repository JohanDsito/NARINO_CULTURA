"""
Las pruebas de concurrencia (pruebas_postgres/) sobre PostgreSQL real.

`config.settings.test` usa SQLite en memoria: bloquea la base entera y no implementa SELECT ... FOR UPDATE, así que dos
pujas o dos compras al mismo tiempo no se pueden reproducir ahí. Esta configuración es la misma de las pruebas, pero con
la base de DATABASE_URL (el servicio de Postgres del job «Concurrencia (Postgres)» de la CI, o uno local en Docker).

Uso (desde Backend/narinocultura_backend):
    DATABASE_URL=postgres://usuario:clave@127.0.0.1:5432/base \
    DJANGO_SETTINGS_MODULE=config.settings.test_postgres python manage.py test pruebas_postgres

Nunca apunta a producción: si DATABASE_URL menciona Railway o el dominio público, no arranca.
"""
import os
from urllib.parse import unquote, urlparse

from .test import *  # noqa: F401,F403

_url = os.environ.get("DATABASE_URL", "")
if not _url.startswith(("postgres://", "postgresql://")):
    raise RuntimeError("config.settings.test_postgres necesita DATABASE_URL con una base PostgreSQL de pruebas.")
if any(marca in _url.lower() for marca in ("railway", "rlwy.net", "narinocultura.uk")):
    raise RuntimeError("config.settings.test_postgres no puede usar la base de producción (Railway).")

_base = urlparse(_url)
DATABASES = {
    "default": {
        "ENGINE": "django.db.backends.postgresql",
        "NAME": _base.path.lstrip("/"),
        "USER": unquote(_base.username or ""),
        "PASSWORD": unquote(_base.password or ""),
        "HOST": _base.hostname or "127.0.0.1",
        "PORT": str(_base.port or 5432),
    }
}
