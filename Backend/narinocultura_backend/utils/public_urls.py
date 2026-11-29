"""Direcciones públicas del producto que salen en correos y páginas del backend."""
from urllib.parse import urlparse

from django.conf import settings

LOCAL_HOSTS = {"localhost", "127.0.0.1", "::1", "0.0.0.0"}


def public_web_url() -> str:
    """Origen de la web si es público (https y no localhost); si no, vacío."""
    parsed = urlparse(settings.FRONTEND_URL)
    if parsed.scheme != "https" or not parsed.hostname or parsed.hostname in LOCAL_HOSTS:
        return ""
    return settings.FRONTEND_URL.rstrip("/")
