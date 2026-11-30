import os

from .base import *  # noqa: F401,F403
from .base import ALLOWED_HOSTS, REST_FRAMEWORK, SECRET_KEY, WOMPI_EVENTS_SECRET

DEBUG = False

if SECRET_KEY == "unsafe-secret-key-change-me":
    raise RuntimeError("SECRET_KEY no puede ser el valor por defecto en produccion.")

if not ALLOWED_HOSTS:
    raise RuntimeError("ALLOWED_HOSTS debe configurarse via variable de entorno en produccion.")

if not WOMPI_EVENTS_SECRET:
    raise RuntimeError("WOMPI_EVENTS_SECRET debe configurarse en produccion para verificar los webhooks de Wompi.")

# En producción CORS nunca queda abierto a cualquier origen, aunque falte CORS_ALLOWED_ORIGINS:
# los navegadores solo aceptan los dominios del frontend listados en esa variable.
CORS_ALLOW_ALL_ORIGINS = False

# HTTPS y headers de seguridad
SECURE_SSL_REDIRECT = True
SECURE_HSTS_SECONDS = 31536000
SECURE_HSTS_INCLUDE_SUBDOMAINS = True
SECURE_HSTS_PRELOAD = True
SECURE_CONTENT_TYPE_NOSNIFF = True
SECURE_BROWSER_XSS_FILTER = True

# Cookies seguras
SESSION_COOKIE_SECURE = True
SESSION_COOKIE_HTTPONLY = True
SESSION_COOKIE_SAMESITE = "Lax"
CSRF_COOKIE_SECURE = True
CSRF_COOKIE_HTTPONLY = True

# Clickjacking
X_FRAME_OPTIONS = "DENY"

# Proxy confiado (Railway usa proxy inverso)
USE_X_FORWARDED_HOST = True
SECURE_PROXY_SSL_HEADER = ("HTTP_X_FORWARDED_PROTO", "https")

# Límites de intentos con la IP real (#237). DRF arma el identificador con X-Forwarded-For: con NUM_PROXIES = n toma
# la IP que agregó el n-ésimo proxy contando desde la derecha, y una IP falsificada al inicio de la cabecera ya no
# cambia el identificador. Sin la variable queda como antes (la cabecera completa): el número de saltos hasta Daphne
# lo confirma quien tiene acceso al despliegue.
_num_proxies = os.environ.get("NUM_PROXIES", "").strip()
if _num_proxies:
    if not _num_proxies.isdigit() or int(_num_proxies) < 1:
        raise RuntimeError("NUM_PROXIES debe ser un entero mayor o igual a 1 (los proxies delante de Daphne).")
    REST_FRAMEWORK = {**REST_FRAMEWORK, "NUM_PROXIES": int(_num_proxies)}

# Los estáticos usan STORAGES["staticfiles"] de base.py (WhiteNoise con manifiesto): el contenedor
# corre collectstatic al arrancar, si no, el admin responde 500 por falta del manifiesto.
