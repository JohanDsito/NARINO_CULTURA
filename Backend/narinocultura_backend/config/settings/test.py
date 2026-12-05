"""
Test settings — use SQLite + in-memory cache so tests run without
PostgreSQL or Redis being available locally.
"""
# Patch Python 3.14 incompatibility: object.__copy__ was removed, breaking
# Django 5.1's BaseContext.__copy__. Apply before Django loads templates.
def _patch_django_context_copy():
    try:
        from django.template.context import BaseContext

        def _fixed_copy(self):
            duplicate = object.__new__(type(self))
            duplicate.__dict__.update({k: v for k, v in self.__dict__.items() if k != "dicts"})
            duplicate.dicts = self.dicts[:]
            return duplicate

        BaseContext.__copy__ = _fixed_copy
    except Exception:
        pass

_patch_django_context_copy()

from .base import *  # noqa: E402, F401, F403

DATABASES = {
    "default": {
        "ENGINE": "django.db.backends.sqlite3",
        "NAME": ":memory:",
    }
}

CACHES = {
    "default": {
        "BACKEND": "django.core.cache.backends.dummy.DummyCache",
    }
}

# Use fast password hasher in tests to avoid Argon2 overhead
PASSWORD_HASHERS = [
    "django.contrib.auth.hashers.MD5PasswordHasher",
]

# Disable throttling in tests (throttle uses cache; DummyCache makes it pass-through anyway)
REST_FRAMEWORK = {
    **REST_FRAMEWORK,  # noqa: F405
    "DEFAULT_THROTTLE_CLASSES": [],
}

# Use in-memory email backend to avoid real SMTP calls and template copy bug in Python 3.14
EMAIL_BACKEND = "django.core.mail.backends.locmem.EmailBackend"

# Disable channel layers (no Redis needed)
CHANNEL_LAYERS = {"default": {"BACKEND": "channels.layers.InMemoryChannelLayer"}}

# Secreto fijo para firmar los webhooks de Wompi en las pruebas
WOMPI_EVENTS_SECRET = "test_events_secret"

# No Celery tasks during tests
CELERY_TASK_ALWAYS_EAGER = True
CELERY_TASK_EAGER_PROPAGATES = True

# Las pruebas no dependen del .env local ni llaman a servicios externos reales
GEMINI_API_KEY = ""
GROQ_API_KEY = ""
RESEND_API_KEY = ""
BREVO_API_KEY = ""
WOMPI_PUBLIC_KEY = ""
WOMPI_PRIVATE_KEY = ""
WOMPI_INTEGRITY_KEY = ""
STORAGES = {**STORAGES, "default": {"BACKEND": "django.core.files.storage.InMemoryStorage"}}  # noqa: F405
# Las subidas de las pruebas también quedan en memoria, aunque pasen de 2,5 MB. Si no, las grandes van a un archivo
# temporal que InMemoryStorage borra mientras sigue abierto: en Linux se puede, pero Windows no lo deja (WinError 32) y
# las pruebas del tope de tamaño fallaban solo ahí. 64 MB cubre el tope más grande (el video, 50 MB) con su excedente.
FILE_UPLOAD_MAX_MEMORY_SIZE = 64 * 1024 * 1024
# Estáticos sin manifiesto: las páginas del admin de Django (que usan CSS/JS estáticos) se pueden renderizar en pruebas
STORAGES["staticfiles"] = {"BACKEND": "django.contrib.staticfiles.storage.StaticFilesStorage"}
