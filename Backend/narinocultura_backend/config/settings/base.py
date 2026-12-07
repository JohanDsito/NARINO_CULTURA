from datetime import timedelta
from decimal import Decimal
from pathlib import Path

from celery.schedules import crontab
from decouple import Csv, config
from dotenv import load_dotenv

load_dotenv()
BASE_DIR = Path(__file__).resolve().parent.parent.parent

# REDIS_URL - Define early since it's used in multiple configurations
REDIS_URL_CONFIGURED = config("REDIS_URL", default="").strip()

SECRET_KEY = config("SECRET_KEY", default="unsafe-secret-key-change-me")
DEBUG = config("DEBUG", default=False, cast=bool)

ALLOWED_HOSTS = [host for host in config(
    "ALLOWED_HOSTS",
    default="",
    cast=Csv(),
) if host]
if not ALLOWED_HOSTS:
    ALLOWED_HOSTS = [
        "localhost",
        "127.0.0.1",
        "narinocultura-production.up.railway.app",
        "*.railway.app",
    ]

INSTALLED_APPS = [
    "django.contrib.admin",
    "django.contrib.auth",
    "django.contrib.contenttypes",
    "django.contrib.sessions",
    "django.contrib.messages",
    "django.contrib.staticfiles",
    "rest_framework",
    "rest_framework_simplejwt",
    "rest_framework_simplejwt.token_blacklist",
    "corsheaders",
    "django_filters",
    "channels",
    "drf_spectacular",
    "django_celery_beat",
    "apps.users.apps.UsersConfig",
    "apps.artists.apps.ArtistsConfig",
    "apps.artworks.apps.ArtworksConfig",
    "apps.marketplace.apps.MarketplaceConfig",
    "apps.auctions.apps.AuctionsConfig",
    "apps.payments.apps.PaymentsConfig",
    "apps.events.apps.EventsConfig",
    "apps.notifications.apps.NotificationsConfig",
    "apps.administration.apps.AdministrationConfig",
    "apps.system.apps.SystemConfig",
    "apps.pilot.apps.PilotConfig",
    "apps.shipping.apps.ShippingConfig",
    "apps.musicians.apps.MusiciansConfig",
    "apps.music_discovery.apps.MusicDiscoveryConfig",
]

MIDDLEWARE = [
    "corsheaders.middleware.CorsMiddleware",
    "whitenoise.middleware.WhiteNoiseMiddleware",
    "django.middleware.security.SecurityMiddleware",
    "django.contrib.sessions.middleware.SessionMiddleware",
    "django.middleware.common.CommonMiddleware",
    "django.middleware.csrf.CsrfViewMiddleware",
    "django.contrib.auth.middleware.AuthenticationMiddleware",
    "django.contrib.messages.middleware.MessageMiddleware",
    "django.middleware.clickjacking.XFrameOptionsMiddleware",
    "apps.system.middleware.ActivityLogMiddleware",
]

ROOT_URLCONF = "config.urls"

TEMPLATES = [
    {
        "BACKEND": "django.template.backends.django.DjangoTemplates",
        "DIRS": [BASE_DIR / "templates"],
        "APP_DIRS": True,
        "OPTIONS": {
            "context_processors": [
                "django.template.context_processors.request",
                "django.contrib.auth.context_processors.auth",
                "django.contrib.messages.context_processors.messages",
            ],
        },
    }
]

WSGI_APPLICATION = "config.wsgi.application"
ASGI_APPLICATION = "config.asgi.application"

DB_ENGINE = config("DB_ENGINE", default="django.db.backends.sqlite3")
if DB_ENGINE.endswith("sqlite3"):
    DATABASES = {"default": {"ENGINE": DB_ENGINE, "NAME": BASE_DIR / "db.sqlite3"}}
else:
    DATABASES = {
        "default": {
            "ENGINE": DB_ENGINE,
            "NAME": config("DB_NAME"),
            "USER": config("DB_USER"),
            "PASSWORD": config("DB_PASSWORD"),
            "HOST": config("DB_HOST"),
            "PORT": config("DB_PORT"),
        }
    }

AUTH_PASSWORD_VALIDATORS = [
    {"NAME": "django.contrib.auth.password_validation.UserAttributeSimilarityValidator"},
    {"NAME": "django.contrib.auth.password_validation.CommonPasswordValidator"},
    {"NAME": "django.contrib.auth.password_validation.NumericPasswordValidator"},
    {"NAME": "utils.password_validators.ProductPasswordValidator"},
]

PASSWORD_HASHERS = [
    "django.contrib.auth.hashers.Argon2PasswordHasher",
    "django.contrib.auth.hashers.PBKDF2PasswordHasher",
    "django.contrib.auth.hashers.PBKDF2SHA1PasswordHasher",
    "django.contrib.auth.hashers.BCryptSHA256PasswordHasher",
]

LANGUAGE_CODE = "es-co"
TIME_ZONE = "America/Bogota"
USE_I18N = True
USE_TZ = True

STATIC_URL = "static/"
STATIC_ROOT = BASE_DIR / "staticfiles"
DEFAULT_AUTO_FIELD = "django.db.models.BigAutoField"

STORAGES = {
    "staticfiles": {
        "BACKEND": "whitenoise.storage.CompressedManifestStaticFilesStorage",
    },
    "default": {
        "BACKEND": "django.core.files.storage.FileSystemStorage",
    },
}

AUTH_USER_MODEL = "users.User"

REST_FRAMEWORK = {
    "DEFAULT_AUTHENTICATION_CLASSES": (
        "rest_framework_simplejwt.authentication.JWTAuthentication",
    ),
    "DEFAULT_PERMISSION_CLASSES": ("rest_framework.permissions.IsAuthenticated",),
    "DEFAULT_PAGINATION_CLASS": "utils.pagination.DefaultPagination",
    "PAGE_SIZE": 20,
    "DEFAULT_FILTER_BACKENDS": (
        "django_filters.rest_framework.DjangoFilterBackend",
        "rest_framework.filters.SearchFilter",
        "rest_framework.filters.OrderingFilter",
    ),
    "DEFAULT_SCHEMA_CLASS": "drf_spectacular.openapi.AutoSchema",
    "DEFAULT_THROTTLE_CLASSES": [
        "rest_framework.throttling.AnonRateThrottle",
        "rest_framework.throttling.UserRateThrottle",
    ],
    "DEFAULT_THROTTLE_RATES": {
        "anon": "200/hour",
        "user": "2000/hour",
        "auth_anon": "20/minute",
        "password_reset_confirm": "10/minute",
        "password_reset": "3/hour",
        "resend_verification": "3/hour",
        "chat": "10/minute",
        "ai": "20/minute",
        # Prueba piloto guiada: cada celular consulta su tarea cada 5 s y el grupo comparte una Wi-Fi
        "pilot": "300/minute",
        # V-0037: el código de entrega tiene 6 caracteres; los intentos se limitan para que no se adivine
        "delivery_code": "10/minute",
    },
}

SPECTACULAR_SETTINGS = {
    "TITLE": "Nariño Cultura API",
    "DESCRIPTION": (
        "Plataforma de marketplace y cultura artística de la región Nariño, Colombia. "
        "Permite a artistas exhibir y subastar obras, gestores culturales organizar eventos "
        "y compradores adquirir arte de forma segura."
    ),
    "VERSION": "1.17.0",
    "SERVE_INCLUDE_SCHEMA": False,
    "COMPONENT_SPLIT_REQUEST": True,
    "TAGS": [
        {"name": "auth", "description": "Autenticación y gestión de sesiones"},
        {"name": "users", "description": "Perfil de usuario"},
        {"name": "artists", "description": "Perfiles de artistas plásticos"},
        {"name": "artworks", "description": "Catálogo de obras de arte"},
        {"name": "marketplace", "description": "Carrito, órdenes y favoritos"},
        {"name": "auctions", "description": "Subastas en tiempo real"},
        {"name": "payments", "description": "Pagos e integración Wompi"},
        {"name": "events", "description": "Eventos culturales"},
        {"name": "musicians", "description": "Perfiles de músicos, bandas y solistas de Nariño"},
        {"name": "music-discovery", "description": "Descubrimiento musical con lenguaje natural"},
        {"name": "admin", "description": "Administración del sistema"},
        {"name": "system", "description": "Health check y utilidades"},
    ],
}

SIMPLE_JWT = {
    "ACCESS_TOKEN_LIFETIME": timedelta(minutes=config("JWT_ACCESS_MINUTES", default=30, cast=int)),
    "REFRESH_TOKEN_LIFETIME": timedelta(days=config("JWT_REFRESH_DAYS", default=7, cast=int)),
    "ROTATE_REFRESH_TOKENS": True,
    "BLACKLIST_AFTER_ROTATION": True,
    "UPDATE_LAST_LOGIN": True,
    # Cada token lleva un hash de la clave del usuario: al cambiarla o restablecerla, los access y refresh
    # emitidos antes dejan de valer al instante (simplejwt los compara en cada petición)
    "CHECK_REVOKE_TOKEN": True,
    "TOKEN_OBTAIN_SERIALIZER": "apps.users.token_serializers.CustomTokenObtainPairSerializer",
}

CORS_ALLOWED_ORIGINS = [o for o in config("CORS_ALLOWED_ORIGINS", default="", cast=Csv()) if o]
CORS_ALLOW_ALL_ORIGINS = config(
    "CORS_ALLOW_ALL_ORIGINS",
    default=(not bool(CORS_ALLOWED_ORIGINS)),
    cast=bool,
)

CSRF_TRUSTED_ORIGINS = [o for o in config("CSRF_TRUSTED_ORIGINS", default="", cast=Csv()) if o]

# WebSockets - Usa Redis si está disponible, sino usa in-memory
if REDIS_URL_CONFIGURED:
    CHANNEL_LAYERS = {
        "default": {
            "BACKEND": "channels_redis.core.RedisChannelLayer",
            "CONFIG": {
                "hosts": [REDIS_URL_CONFIGURED],
            },
        }
    }
else:
    # TEMPORAL: Channel layer en memoria (subastas solo funcionan en una instancia)
    CHANNEL_LAYERS = {
        "default": {
            "BACKEND": "channels.layers.InMemoryChannelLayer"
        }
    }

# Email Configuration
EMAIL_BACKEND = config("EMAIL_BACKEND", default="django.core.mail.backends.smtp.EmailBackend")
EMAIL_HOST = config("EMAIL_HOST", default="smtp.gmail.com")
EMAIL_PORT = config("EMAIL_PORT", default=587, cast=int)
EMAIL_USE_TLS = config("EMAIL_USE_TLS", default=True, cast=bool)
EMAIL_HOST_USER = config("EMAIL_HOST_USER", default="")
EMAIL_HOST_PASSWORD = config("EMAIL_HOST_PASSWORD", default="")
# Railway (plan Hobby) bloquea los puertos SMTP: sin timeout, el respaldo SMTP colgaría al worker
EMAIL_TIMEOUT = config("EMAIL_TIMEOUT", default=10, cast=int)
DEFAULT_FROM_EMAIL = config("DEFAULT_FROM_EMAIL", default="noreply@narinocultura.uk")
# Nombre visible del remitente: "Nariño Cultura <noreply@...>"
EMAIL_FROM_NAME = config("EMAIL_FROM_NAME", default="Nariño Cultura")

# Resend Configuration
RESEND_API_KEY = config("RESEND_API_KEY", default="")
RESEND_FROM_EMAIL = config("RESEND_FROM_EMAIL", default="noreply@narinocultura.uk")

# Optional Brevo Configuration (no usado por defecto)
BREVO_API_KEY = config("BREVO_API_KEY", default="")
BREVO_FROM_EMAIL = config("BREVO_FROM_EMAIL", default="noreply@narinocultura.uk")

# Notificaciones push al celular (services/push_service.py): el contenido del .json de la cuenta de servicio de
# Firebase. Vacío = push apagado; los avisos siguen en la bandeja y por correo.
FIREBASE_CREDENTIALS_JSON = config("FIREBASE_CREDENTIALS_JSON", default="")

# Inteligencia artificial (services/llm.py). Ambas llaves son de capa gratuita: sin facturación
# activada no generan cobros, al agotar la cuota responden 429 y se usa el siguiente proveedor
# o las reglas locales. Sin ninguna llave, las funciones de IA responden solo con reglas.
GEMINI_API_KEY = config("GEMINI_API_KEY", default=config("GOOGLE_API_KEY", default=""))
# El alias "-latest" apunta siempre al Flash-Lite vigente: no se rompe cuando Google retira una versión
GEMINI_MODEL = config("GEMINI_MODEL", default="gemini-flash-lite-latest")
GROQ_API_KEY = config("GROQ_API_KEY", default="")
GROQ_MODEL = config("GROQ_MODEL", default="openai/gpt-oss-120b")
# Orden en que se prueban los proveedores para texto. Groq va primero porque responde en ~1 s
# de forma estable, mientras que la capa gratuita de Gemini tiene picos de 5-15 s. Las imágenes
# (afiches) siempre van a Gemini, el único con visión.
AI_PROVIDERS = config("AI_PROVIDERS", default="groq,gemini", cast=lambda v: [p.strip() for p in v.split(",") if p.strip()])
# Si un proveedor tarda más que esto se pasa al siguiente: acota los picos de latencia
AI_TIMEOUT_SECONDS = config("AI_TIMEOUT_SECONDS", default=8, cast=int)
FRONTEND_URL = config(
    "FRONTEND_URL",
    default=config("FRONTEND_BASE_URL", default="http://localhost:5173"),
)
API_BASE_URL = config("API_BASE_URL", default="http://localhost:8000")
# Enlace de descarga del APK de la app: botón "Descargar la app" de la página de compartir (vacío = sin botón)
APK_DOWNLOAD_URL = config("APK_DOWNLOAD_URL", default="")

WOMPI_BASE_URL = config("WOMPI_BASE_URL", default="https://sandbox.wompi.co/v1")
WOMPI_PUBLIC_KEY = config("WOMPI_PUBLIC_KEY", default="")
WOMPI_PRIVATE_KEY = config("WOMPI_PRIVATE_KEY", default="")
WOMPI_INTEGRITY_KEY = config("WOMPI_INTEGRITY_KEY", default="")
# Secreto de eventos (Dashboard de Wompi > Mi cuenta > Secretos para integración técnica).
# Firma los webhooks; es distinto de la llave de integridad usada por el widget.
WOMPI_EVENTS_SECRET = config("WOMPI_EVENTS_SECRET", default="")

# Celery - Usa Redis si está disponible, sino ejecuta tareas sincronamente
if REDIS_URL_CONFIGURED:
    CELERY_BROKER_URL = REDIS_URL_CONFIGURED
    CELERY_RESULT_BACKEND = REDIS_URL_CONFIGURED
else:
    # Sin broker las tareas se ejecutan en el mismo proceso (con namespace="CELERY",
    # los nombres antiguos CELERY_ALWAYS_EAGER se ignoraban y las tareas nunca corrían)
    CELERY_TASK_ALWAYS_EAGER = True
    CELERY_TASK_EAGER_PROPAGATES = True
    CELERY_BROKER_URL = "memory://"
    CELERY_RESULT_BACKEND = "cache+memory://"

# Si Redis no está listo al arrancar el worker, reintenta (el comportamiento de siempre; Celery 6 lo pide explícito)
CELERY_BROKER_CONNECTION_RETRY_ON_STARTUP = True
CELERY_ACCEPT_CONTENT = ["json"]
CELERY_TASK_SERIALIZER = "json"
CELERY_RESULT_SERIALIZER = "json"
CELERY_TIMEZONE = "America/Bogota"
CELERY_BEAT_SCHEDULE = {
    "close-expired-auctions": {
        "task": "apps.auctions.tasks.close_expired_auctions",
        "schedule": 60.0,
    },
    "expire-unpaid-auction-orders": {
        "task": "apps.auctions.tasks.expire_unpaid_auction_orders",
        "schedule": 900.0,
    },
    "send-auction-payment-reminders": {
        "task": "apps.auctions.tasks.send_auction_payment_reminders",
        "schedule": 900.0,
    },
    "expire-unpaid-direct-orders": {
        "task": "apps.marketplace.tasks.expire_unpaid_direct_orders",
        "schedule": 300.0,
    },
    "send-event-reminders": {
        "task": "apps.events.tasks.send_event_reminders",
        "schedule": 900.0,
    },
    # A una hora fija y no cada 86400 s: Beat guarda su calendario en un archivo que se pierde en cada despliegue
    # (Railway), y con despliegues diarios una tarea "cada 24 h" nunca llegaría a correr.
    # Limpia las filas vencidas de la lista de refresh tokens (OutstandingToken/BlacklistedToken)
    "flush-expired-tokens": {
        "task": "apps.users.tasks.flush_expired_tokens",
        "schedule": crontab(hour=4, minute=0),
    },
    "purge-expired-data": {
        "task": "apps.system.tasks.purge_expired_data",
        "schedule": crontab(hour=3, minute=30),
    },
    # RF40: una vez al día, en horario de oficina, para que el correo llegue cuando la persona puede atenderlo
    "send-profile-reminders": {
        "task": "apps.artists.tasks.send_profile_reminders",
        "schedule": crontab(hour=10, minute=0),
    },
    # V-0037: recordatorios de despacho, aviso de atrasos y pedidos sin recoger, en horario de oficina
    "send-shipment-reminders": {
        "task": "apps.shipping.tasks.send_shipment_reminders",
        "schedule": crontab(hour=9, minute=0),
    },
    # V-0037: confirmación automática de entregas y liberación de pagos; cada hora (cada paso se hace una sola vez)
    "close-shipments-and-release-payouts": {
        "task": "apps.shipping.tasks.close_shipments_and_release_payouts",
        "schedule": crontab(minute=15),
    },
}

# Versiones vigentes de la política de privacidad y de los Términos y condiciones (V-0037): la cuenta guarda las que
# aceptó; si no son estas, no puede comprar, pujar ni vender hasta aceptarlas (services/aceptacion_legal.py)
PRIVACY_POLICY_VERSION = "1.7"
TERMS_VERSION = "1.0"

# Plazos de conservación de la política de privacidad: registros de seguridad y de notificaciones, 1 año;
# órdenes de compra con sus pagos, 10 años (art. 60 del Código de Comercio y art. 28 de la Ley 962 de 2005)
LOG_RETENTION_DAYS = config("LOG_RETENTION_DAYS", default=365, cast=int)
ORDER_RETENTION_DAYS = config("ORDER_RETENTION_DAYS", default=3650, cast=int)

# Con cuántas horas de anticipación se recuerda un evento a sus inscritos (RF33)
EVENT_REMINDER_HOURS = config("EVENT_REMINDER_HOURS", default=24, cast=int)
# V-0037: la liquidación se libera a los 5 días hábiles de la entrega (el plazo del retracto, Ley 1480); un envío
# atrasado se avisa a los 2 días hábiles del plazo de despacho; uno enviado se recuerda al día 5 y se da por
# entregado al día 7
PAYOUT_HOLD_BUSINESS_DAYS = config("PAYOUT_HOLD_BUSINESS_DAYS", default=5, cast=int)
SHIPMENT_LATE_BUSINESS_DAYS = config("SHIPMENT_LATE_BUSINESS_DAYS", default=2, cast=int)
SHIPMENT_CONFIRM_REMINDER_DAYS = config("SHIPMENT_CONFIRM_REMINDER_DAYS", default=5, cast=int)
SHIPMENT_AUTO_CONFIRM_DAYS = config("SHIPMENT_AUTO_CONFIRM_DAYS", default=7, cast=int)
# Un pedido listo para recoger que nadie recoge no se da por entregado (sin el código no hay prueba): a los 5 días
# hábiles se le recuerda al comprador y a los 10 se avisa a la administración para resolverlo
SHIPMENT_PICKUP_REMINDER_BUSINESS_DAYS = config("SHIPMENT_PICKUP_REMINDER_BUSINESS_DAYS", default=5, cast=int)
SHIPMENT_PICKUP_STALE_BUSINESS_DAYS = config("SHIPMENT_PICKUP_STALE_BUSINESS_DAYS", default=10, cast=int)
# V-0037 (F): un retracto se reembolsa a más tardar a los 30 días de pedido (Ley 1480, art. 47); a los 20, si el artista
# no ha confirmado la devolución, se avisa a la administración
CLAIM_REFUND_DEADLINE_DAYS = 30
CLAIM_RETURN_ALERT_DAYS = config("CLAIM_RETURN_ALERT_DAYS", default=20, cast=int)
# RF40: días sin actividad antes de recordarle al artista que actualice su perfil (y entre dos recordatorios)
PROFILE_REMINDER_DAYS = config("PROFILE_REMINDER_DAYS", default=30, cast=int)

# Horas que una compra directa reserva sus obras mientras se paga; después vuelven al catálogo
DIRECT_ORDER_PAYMENT_HOURS = config("DIRECT_ORDER_PAYMENT_HOURS", default=2, cast=int)

# Horas que tiene el ganador de una subasta para pagar antes de que la obra se libere
AUCTION_PAYMENT_HOURS = config("AUCTION_PAYMENT_HOURS", default=48, cast=int)

# Cuánto debe subir cada puja, en porcentaje del precio actual (HU-27); la primera, sobre el precio base. Con 0, basta
# con superar el precio actual.
AUCTION_MIN_INCREMENT_PCT = config("AUCTION_MIN_INCREMENT_PCT", default="5", cast=Decimal)

# Comisión de la plataforma sobre cada venta, en porcentaje (#480). La liquidación de cada artista guarda el valor
# bruto, la comisión y el neto que se le transfiere. Con 0 (por defecto), el artista recibe todo.
# Un valor fuera de 0 a 100 lo rechaza la revisión `payments.E001` al arrancar (`apps/payments/checks.py`).
PLATFORM_COMMISSION_PERCENT = config("PLATFORM_COMMISSION_PERCENT", default="0", cast=Decimal)

# Dónde se «recogen» las obras de prueba del piloto (V-0037, I): la T5 elige «Recoger en persona» y no pide una
# dirección real. No se entrega nada: el pago de prueba de Wompi no vende una obra real.
PILOT_PICKUP_POINT = "Punto de prueba del piloto (no es una dirección real)"

# Ventana en la que varias visitas del mismo usuario (o IP) a una obra cuentan como una sola vista
ARTWORK_VIEW_WINDOW_SECONDS = config("ARTWORK_VIEW_WINDOW_SECONDS", default=3600, cast=int)

# Cache - Usa Redis si está disponible, sino usa memoria local
if REDIS_URL_CONFIGURED:
    CACHES = {
        "default": {
            "BACKEND": "django_redis.cache.RedisCache",
            "LOCATION": REDIS_URL_CONFIGURED,
            "OPTIONS": {"CLIENT_CLASS": "django_redis.client.DefaultClient"},
            "KEY_PREFIX": "narino",
        }
    }
else:
    # TEMPORAL: Fallback a cache en memoria mientras no hay Redis
    CACHES = {
        "default": {
            "BACKEND": "django.core.cache.backends.locmem.LocMemCache",
            "LOCATION": "narino-cache",
        }
    }

# Media files — Cloudinary (producción) o filesystem local (desarrollo)
CLOUDINARY_CLOUD_NAME = config("CLOUDINARY_CLOUD_NAME", default="")
CLOUDINARY_API_KEY = config("CLOUDINARY_API_KEY", default="")
CLOUDINARY_API_SECRET = config("CLOUDINARY_API_SECRET", default="")

if CLOUDINARY_CLOUD_NAME and CLOUDINARY_API_KEY and CLOUDINARY_API_SECRET:
    import cloudinary
    cloudinary.config(
        cloud_name=CLOUDINARY_CLOUD_NAME,
        api_key=CLOUDINARY_API_KEY,
        api_secret=CLOUDINARY_API_SECRET,
        secure=True,
    )
    INSTALLED_APPS += ["cloudinary_storage", "cloudinary"]
    STORAGES["default"]["BACKEND"] = "cloudinary_storage.storage.MediaCloudinaryStorage"
    MEDIA_URL = f"https://res.cloudinary.com/{CLOUDINARY_CLOUD_NAME}/"
    # PREFIX vacío: sin él, django-cloudinary-storage antepone MEDIA_URL a la carpeta y le pide a Cloudinary
    # la carpeta "https://res.cloudinary.com/<cloud>/musicians/profiles". Cloudinary deja "https:/..." (una
    # barra) en el public_id, url() ya no reconoce el prefijo y lo vuelve a anteponer: la foto queda con la
    # URL duplicada y responde 404. Con PREFIX vacío la carpeta es "musicians/profiles" y la URL es la
    # estándar (<MEDIA_URL>image/upload/v1/<public_id>), que también sirve los archivos subidos antes.
    CLOUDINARY_STORAGE = {
        "CLOUD_NAME": CLOUDINARY_CLOUD_NAME,
        "API_KEY": CLOUDINARY_API_KEY,
        "API_SECRET": CLOUDINARY_API_SECRET,
        "PREFIX": "",
    }
else:
    MEDIA_URL = "/media/"
    MEDIA_ROOT = BASE_DIR / "mediafiles"

# Structured logging
LOGGING = {
    "version": 1,
    "disable_existing_loggers": False,
    "formatters": {
        "json": {
            "()": "pythonjsonlogger.jsonlogger.JsonFormatter",
            "format": "%(asctime)s %(name)s %(levelname)s %(message)s",
        },
    },
    "handlers": {
        "console": {
            "class": "logging.StreamHandler",
            "formatter": "json",
        },
    },
    "root": {
        "handlers": ["console"],
        "level": "WARNING",
    },
    "loggers": {
        "django": {"handlers": ["console"], "level": "WARNING", "propagate": False},
        "apps": {"handlers": ["console"], "level": "INFO", "propagate": False},
        "services": {"handlers": ["console"], "level": "INFO", "propagate": False},
    },
}

