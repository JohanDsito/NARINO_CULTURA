"""
Las pruebas de concurrencia (pruebas_postgres/) sobre PostgreSQL real.

`config.settings.test` usa SQLite en memoria: bloquea la base entera y no implementa SELECT ... FOR UPDATE, así que dos
pujas o dos compras al mismo tiempo no se pueden reproducir ahí. Esta configuración es la misma de las pruebas, pero con
la base de DATABASE_URL (el servicio de Postgres del job «Concurrencia (Postgres)» de la CI, o uno local en Docker).

También usa un Redis real (REDIS_URL), como producción: el broker y los resultados de Celery y la capa de canales
del WebSocket de las subastas (pruebas_postgres/test_redis.py).

Uso (desde Backend/narinocultura_backend):
    DATABASE_URL=postgres://usuario:clave@127.0.0.1:5432/base REDIS_URL=redis://127.0.0.1:6379/0 \
    DJANGO_SETTINGS_MODULE=config.settings.test_postgres python manage.py test pruebas_postgres

Nunca apunta a producción: si DATABASE_URL o REDIS_URL mencionan Railway o el dominio público, no arranca.
"""
import os
from urllib.parse import unquote, urlparse

from .test import *  # noqa: F401,F403

_url = os.environ.get("DATABASE_URL", "")
if not _url.startswith(("postgres://", "postgresql://")):
    raise RuntimeError("config.settings.test_postgres necesita DATABASE_URL con una base PostgreSQL de pruebas.")
_redis = os.environ.get("REDIS_URL", "")
if not _redis.startswith("redis://"):
    raise RuntimeError("config.settings.test_postgres necesita REDIS_URL con un Redis de pruebas.")
if any(marca in valor.lower() for valor in (_url, _redis) for marca in ("railway", "rlwy.net", "narinocultura.uk")):
    raise RuntimeError("config.settings.test_postgres no puede usar la base ni el Redis de producción (Railway).")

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

# Como en producción: las tareas van por el broker y un worker las corre; los mensajes del WebSocket, por Redis
CELERY_BROKER_URL = CELERY_RESULT_BACKEND = _redis
CELERY_TASK_ALWAYS_EAGER = False
CELERY_TASK_EAGER_PROPAGATES = False
CHANNEL_LAYERS = {"default": {"BACKEND": "channels_redis.core.RedisChannelLayer", "CONFIG": {"hosts": [_redis]}}}
