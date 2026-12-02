from django.conf import settings
from django.db import models
from django.utils.text import slugify

from utils.media import UPLOAD_PATH_MAX_LENGTH, UniqueUploadPath
from utils.models import TimeStampedUUIDModel
from utils.storage import video_storage


class ArtistProfile(TimeStampedUUIDModel):
    class ProfileType(models.TextChoices):
        # RF41: un taller o agrupación lista a sus colaboradores con su oficio
        INDIVIDUAL = "INDIVIDUAL", "Creador individual"
        TALLER = "TALLER", "Taller o agrupación"

    user = models.OneToOneField(settings.AUTH_USER_MODEL, on_delete=models.CASCADE)
    profile_type = models.CharField(max_length=12, choices=ProfileType.choices, default=ProfileType.INDIVIDUAL)
    # RF44: contacto profesional que se muestra en el perfil público (distinto del correo de la cuenta)
    contact_email = models.EmailField(blank=True)
    contact_phone = models.CharField(max_length=30, blank=True)
    # RF43: respaldo institucional; solo lo cambia un administrador
    is_endorsed = models.BooleanField(default=False)
    endorsed_at = models.DateTimeField(null=True, blank=True)
    # RF40: último recordatorio para mantener el perfil activo (se guarda con update(): no cuenta como actividad)
    last_reminder_at = models.DateTimeField(null=True, blank=True)
    slug = models.SlugField(unique=True, max_length=120)
    artistic_name = models.CharField(max_length=120)
    bio = models.TextField(blank=True)
    trajectory = models.TextField(blank=True)
    discipline = models.CharField(max_length=120, blank=True)
    city = models.CharField(max_length=120, blank=True)
    website_url = models.URLField(blank=True)
    instagram_url = models.URLField(blank=True)
    facebook_url = models.URLField(blank=True)
    tiktok_url = models.URLField(blank=True)
    profile_image = models.FileField(
        upload_to=UniqueUploadPath("artists/profiles"), max_length=UPLOAD_PATH_MAX_LENGTH,
        blank=True,
    )
    followers_count = models.PositiveIntegerField(default=0)
    is_public = models.BooleanField(default=True)

    class Meta:
        ordering = ["-created_at"]
        indexes = [models.Index(fields=["slug"]), models.Index(fields=["is_public"])]

    def __str__(self):
        return self.artistic_name

    @staticmethod
    def generate_unique_slug(artistic_name: str) -> str:
        base = slugify(artistic_name)[:110] or "artista"
        slug = base
        i = 1
        while ArtistProfile.objects.filter(slug=slug).exists():
            i += 1
            slug = f"{base}-{i}"
        return slug


class Follow(TimeStampedUUIDModel):
    follower = models.ForeignKey(
        settings.AUTH_USER_MODEL, on_delete=models.CASCADE, related_name="following"
    )
    artist = models.ForeignKey(
        ArtistProfile, on_delete=models.CASCADE, related_name="followers"
    )

    class Meta:
        ordering = ["-created_at"]
        constraints = [
            models.UniqueConstraint(fields=["follower", "artist"], name="uniq_follow_follower_artist")
        ]
        indexes = [models.Index(fields=["artist", "-created_at"])]

    def __str__(self):
        return f"{self.follower_id} -> {self.artist_id}"


class PortfolioItem(TimeStampedUUIDModel):
    """Imagen o video del portafolio multimedia del artista (#70), con título, descripción y su orden.

    La imagen y el video van en campos distintos porque Cloudinary guarda el video en otro almacenamiento: cada
    elemento usa solo el campo de su tipo."""

    class Kind(models.TextChoices):
        IMAGEN = "IMAGEN", "Imagen"
        VIDEO = "VIDEO", "Video"

    artist = models.ForeignKey(ArtistProfile, on_delete=models.CASCADE, related_name="portfolio_items")
    kind = models.CharField(max_length=10, choices=Kind.choices)
    image = models.FileField(
        upload_to=UniqueUploadPath("artists/portfolio/images"), max_length=UPLOAD_PATH_MAX_LENGTH,
        blank=True,
    )
    video = models.FileField(
        upload_to=UniqueUploadPath("artists/portfolio/videos"), max_length=UPLOAD_PATH_MAX_LENGTH,
        storage=video_storage, blank=True,
    )
    title = models.CharField(max_length=120)
    description = models.TextField(max_length=1000, blank=True)
    position = models.PositiveIntegerField(default=0)

    class Meta:
        ordering = ["position", "created_at"]
        indexes = [models.Index(fields=["artist", "position"])]

    def __str__(self):
        return self.title

    @property
    def file(self):
        return self.video if self.kind == self.Kind.VIDEO else self.image



class ArtistService(TimeStampedUUIDModel):
    """RF42: oficio o servicio adicional del creador (p. ej. «Talla en madera»), visible y buscable."""

    artist = models.ForeignKey(ArtistProfile, on_delete=models.CASCADE, related_name="services")
    name = models.CharField(max_length=60)
    position = models.PositiveIntegerField(default=0)

    class Meta:
        ordering = ["position", "created_at"]
        indexes = [models.Index(fields=["artist", "position"])]

    def __str__(self):
        return self.name


class WorkshopMember(TimeStampedUUIDModel):
    """RF41: colaborador de un taller o agrupación, con su oficio («del maestro a la costurera»).

    Si el colaborador tiene perfil en la plataforma, se enlaza; si no, basta su nombre."""

    workshop = models.ForeignKey(ArtistProfile, on_delete=models.CASCADE, related_name="members")
    name = models.CharField(max_length=120)
    trade = models.CharField(max_length=80)
    member_artist = models.ForeignKey(
        ArtistProfile, on_delete=models.SET_NULL, null=True, blank=True, related_name="workshops"
    )
    position = models.PositiveIntegerField(default=0)

    class Meta:
        ordering = ["position", "created_at"]
        indexes = [models.Index(fields=["workshop", "position"])]

    def __str__(self):
        return f"{self.name} ({self.trade})"


class PayoutAccount(TimeStampedUUIDModel):
    """Datos de pago del artista (#480): a quién y adónde le transfiere la plataforma lo que le corresponde de sus
    ventas. Una cuenta bancaria o un Nequi.

    Son datos personales y financieros: solo los ven completos el propio artista y un administrador; en cualquier
    otra respuesta van enmascarados (`masked`). Se borran con la cuenta del artista."""

    class DocumentType(models.TextChoices):
        CC = "CC", "Cédula de ciudadanía"
        CE = "CE", "Cédula de extranjería"
        NIT = "NIT", "NIT"
        PASAPORTE = "PASAPORTE", "Pasaporte"

    class Method(models.TextChoices):
        BANCO = "BANCO", "Cuenta bancaria"
        NEQUI = "NEQUI", "Nequi"

    class AccountType(models.TextChoices):
        AHORROS = "AHORROS", "Ahorros"
        CORRIENTE = "CORRIENTE", "Corriente"

    artist = models.OneToOneField(ArtistProfile, on_delete=models.CASCADE, related_name="payout_account")
    holder_name = models.CharField(max_length=120)
    document_type = models.CharField(max_length=10, choices=DocumentType.choices)
    document_number = models.CharField(max_length=20)
    method = models.CharField(max_length=5, choices=Method.choices)
    bank_name = models.CharField(max_length=80, blank=True)
    account_type = models.CharField(max_length=10, choices=AccountType.choices, blank=True)
    account_number = models.CharField(max_length=30, blank=True)
    nequi_phone = models.CharField(max_length=10, blank=True)

    def __str__(self):
        return f"{self.holder_name} ({self.get_method_display()})"

    @staticmethod
    def mask(value: str) -> str:
        """Solo los últimos 4 caracteres: «•••• 1234»."""
        return f"•••• {value[-4:]}" if value else ""

    def masked(self) -> dict:
        """Lo que se puede mostrar fuera del perfil del propio artista y del panel de administración."""
        return {
            "holder_name": self.holder_name,
            "method": self.method,
            "bank_name": self.bank_name,
            "account": self.mask(self.account_number if self.method == self.Method.BANCO else self.nequi_phone),
        }
