"""Direcciones públicas del producto que salen en correos y páginas del backend."""
from urllib.parse import urlparse

from django.conf import settings

LOCAL_HOSTS = {"localhost", "127.0.0.1", "::1", "0.0.0.0"}


def _public_https_origin(url: str) -> str:
    parsed = urlparse(url or "")
    if parsed.scheme != "https" or not parsed.hostname or parsed.hostname in LOCAL_HOSTS:
        return ""
    return url.rstrip("/")


def public_web_url() -> str:
    """Origen de la web si es público (https y no localhost); si no, vacío."""
    return _public_https_origin(settings.FRONTEND_URL)


def public_api_url() -> str:
    """Origen del backend si es público (https y no localhost); si no, vacío."""
    return _public_https_origin(getattr(settings, "API_BASE_URL", ""))
