import secrets
from datetime import timedelta

from django.conf import settings
from django.contrib.auth.models import AbstractBaseUser, PermissionsMixin
from django.db import models
from django.utils import timezone

from apps.users.managers import UserManager
from utils.media import UPLOAD_PATH_MAX_LENGTH, UniqueUploadPath
from utils.models import TimeStampedUUIDModel

# Subastas ganadas sin pagar con las que se bloquean las pujas de la cuenta (#508)
UNPAID_AUCTION_WINS_LIMIT = 2


class User(TimeStampedUUIDModel, AbstractBaseUser, PermissionsMixin):
    class Role(models.TextChoices):
        ARTISTA = "ARTISTA", "Artista"
        COMPRADOR = "COMPRADOR", "Comprador"
        GESTOR_CULTURAL = "GESTOR_CULTURAL", "Gestor cultural"
        ADMINISTRADOR = "ADMINISTRADOR", "Administrador"

    email = models.EmailField(unique=True)
    first_name = models.CharField(max_length=150, blank=True)
    last_name = models.CharField(max_length=150, blank=True)
    role = models.CharField(max_length=20, choices=Role.choices)
    is_active = models.BooleanField(default=True)
    is_verified = models.BooleanField(default=False)
    is_staff = models.BooleanField(default=False)
    phone = models.CharField(max_length=30, blank=True)
    avatar = models.FileField(
        upload_to=UniqueUploadPath("avatars"), max_length=UPLOAD_PATH_MAX_LENGTH,
        blank=True, null=True,
    )
    # Contacto y redes de la cuenta, para cualquier rol (#512). Opcionales; solo se publican con show_public_contact
    # (apagado por defecto) y solo para quien organiza eventos (ver apps/users/public_contact.py).
    # default + db_default: los INSERT del contenedor anterior (que no conoce estos campos) no fallan en un despliegue
    website_url = models.URLField(blank=True, default="", db_default="")
    instagram_url = models.URLField(blank=True, default="", db_default="")
    facebook_url = models.URLField(blank=True, default="", db_default="")
    tiktok_url = models.URLField(blank=True, default="", db_default="")
    youtube_url = models.URLField(blank=True, default="", db_default="")
    show_public_contact = models.BooleanField(default=False, db_default=False)
    # Constancia del consentimiento (Ley 1581 de 2012): versión de la política que aceptó al registrarse y cuándo.
    # Las cuentas anteriores a este registro (y las creadas por un administrador) quedan en blanco / NULL.
    # default + db_default: los INSERT del contenedor anterior (que no conoce este campo) no fallan en un despliegue
    privacy_policy_version = models.CharField(max_length=20, blank=True, default="", db_default="")
    privacy_accepted_at = models.DateTimeField(null=True, blank=True)
    # V-0037 (G): la versión de los Términos y condiciones que aceptó y cuándo; en blanco si aún no los acepta
    terms_version = models.CharField(max_length=20, blank=True, default="", db_default="")
    terms_accepted_at = models.DateTimeField(null=True, blank=True)
    # Subastas ganadas que vencieron sin pagar (#508). A la segunda, la cuenta no puede pujar hasta que un
    # administrador la habilite, lo que reinicia el conteo.
    unpaid_auction_wins = models.PositiveSmallIntegerField(default=0, db_default=0)

    # Enlaces de la cuenta (#512). Solo el gestor cultural y el artista los publican; los demás roles no los guardan
    # (#518, Ley 1581: principio de finalidad)
    ACCOUNT_LINKS = ("website_url", "instagram_url", "facebook_url", "tiktok_url", "youtube_url")
    PUBLISHING_ROLES = (Role.GESTOR_CULTURAL, Role.ARTISTA)

    objects = UserManager()

    USERNAME_FIELD = "email"
    REQUIRED_FIELDS = []

    class Meta:
        ordering = ["-created_at"]
        indexes = [models.Index(fields=["email"])]

    @property
    def bids_blocked(self) -> bool:
        return self.unpaid_auction_wins >= UNPAID_AUCTION_WINS_LIMIT

    @property
    def publishes_contact(self) -> bool:
        return self.role in self.PUBLISHING_ROLES

    def save(self, *args, **kwargs):
        # Al pasar a un rol que no publica (desde el panel o el admin de Django), sus enlaces y el interruptor se borran
        if not self.publishes_contact:
            for campo in self.ACCOUNT_LINKS:
                setattr(self, campo, "")
            self.show_public_contact = False
            campos = kwargs.get("update_fields")
            if campos is not None and "role" in campos:
                kwargs["update_fields"] = {*campos, *self.ACCOUNT_LINKS, "show_public_contact"}
        super().save(*args, **kwargs)

    def __str__(self):
        return self.email


class EmailVerification(TimeStampedUUIDModel):
    user = models.ForeignKey(settings.AUTH_USER_MODEL, on_delete=models.CASCADE)
    token = models.CharField(max_length=255, unique=True, db_index=True)
    expires_at = models.DateTimeField()
    used = models.BooleanField(default=False)

    class Meta:
        ordering = ["-created_at"]
        indexes = [models.Index(fields=["token", "used", "expires_at"])]

    def __str__(self):
        return f"EmailVerification({self.user_id})"

    @staticmethod
    def issue_for_user(user, ttl_hours: int = 24) -> "EmailVerification":
        return EmailVerification.objects.create(
            user=user,
            token=secrets.token_urlsafe(32),
            expires_at=timezone.now() + timedelta(hours=ttl_hours),
        )

    def is_valid(self) -> bool:
        return (not self.used) and self.expires_at >= timezone.now()


class PasswordReset(TimeStampedUUIDModel):
    user = models.ForeignKey(settings.AUTH_USER_MODEL, on_delete=models.CASCADE)
    token = models.CharField(max_length=255, unique=True, db_index=True)
    expires_at = models.DateTimeField()
    used = models.BooleanField(default=False)

    class Meta:
        ordering = ["-created_at"]
        indexes = [models.Index(fields=["token", "used", "expires_at"])]

    def __str__(self):
        return f"PasswordReset({self.user_id})"

    @staticmethod
    def issue_for_user(user, ttl_hours: int = 2) -> "PasswordReset":
        return PasswordReset.objects.create(
            user=user,
            token=secrets.token_urlsafe(32),
            expires_at=timezone.now() + timedelta(hours=ttl_hours),
        )

    def is_valid(self) -> bool:
        return (not self.used) and self.expires_at >= timezone.now()

