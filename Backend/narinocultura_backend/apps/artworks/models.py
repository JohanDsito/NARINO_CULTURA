from django.db import models
from django.db.models import Q

from apps.artists.models import ArtistProfile
from utils.media import UPLOAD_PATH_MAX_LENGTH, UniqueUploadPath
from utils.models import TimeStampedUUIDModel


class Category(models.Model):
    id = models.AutoField(primary_key=True)
    name = models.CharField(max_length=120, unique=True)
    slug = models.SlugField(unique=True, max_length=140)
    description = models.TextField(blank=True)

    class Meta:
        ordering = ["name"]

    def __str__(self):
        return self.name


class ArtworkQuerySet(models.QuerySet):
    def reales(self):
        """Sin las obras de prueba del piloto (V-0036): no cuentan en el catálogo, las recomendaciones ni las cifras."""
        return self.filter(is_pilot_test=False)


class Artwork(TimeStampedUUIDModel):
    class Status(models.TextChoices):
        DISPONIBLE = "DISPONIBLE", "Disponible"
        EN_SUBASTA = "EN_SUBASTA", "En subasta"
        VENDIDA = "VENDIDA", "Vendida"
        INACTIVA = "INACTIVA", "Inactiva"

    artist = models.ForeignKey(ArtistProfile, on_delete=models.CASCADE, related_name="artworks")
    title = models.CharField(max_length=255)
    description = models.TextField(blank=True)
    technique = models.CharField(max_length=120, blank=True)
    dimensions = models.CharField(max_length=120, blank=True)
    # Medidas para el envío (V-0037): opcionales. Si vienen, `dimensions` se arma con ellas («60 × 40 × 3 cm»)
    height_cm = models.DecimalField(max_digits=6, decimal_places=1, null=True, blank=True)
    width_cm = models.DecimalField(max_digits=6, decimal_places=1, null=True, blank=True)
    depth_cm = models.DecimalField(max_digits=6, decimal_places=1, null=True, blank=True)
    weight_kg = models.DecimalField(max_digits=6, decimal_places=2, null=True, blank=True)
    is_fragile = models.BooleanField(default=False, db_default=False)
    material = models.CharField(max_length=120, blank=True)
    price = models.DecimalField(max_digits=12, decimal_places=2)
    category = models.ForeignKey(Category, null=True, blank=True, on_delete=models.SET_NULL)
    status = models.CharField(max_length=20, choices=Status.choices, default=Status.INACTIVA)
    main_image_url = models.URLField(blank=True)
    # FileField used instead of ImageField — upgrade to ImageField once Pillow supports Python 3.14+
    main_image = models.FileField(
        upload_to=UniqueUploadPath("artworks/covers"), max_length=UPLOAD_PATH_MAX_LENGTH,
        null=True, blank=True,
    )
    ai_tags = models.JSONField(default=dict, blank=True)
    ai_description = models.TextField(blank=True)
    views_count = models.PositiveIntegerField(default=0)
    # Obra de prueba del piloto (V-0036): la marca el administrador. Solo la compran los participantes en su sesión,
    # con el pago de prueba de Wompi, y no sale en el catálogo, las recomendaciones, las cifras ni las liquidaciones
    is_pilot_test = models.BooleanField(default=False)

    objects = ArtworkQuerySet.as_manager()

    class Meta:
        ordering = ["-created_at"]
        indexes = [
            models.Index(fields=["status", "-created_at"]),
            models.Index(fields=["artist", "-created_at"]),
            models.Index(fields=["category", "-created_at"]),
            models.Index(fields=["price"]),
        ]
        constraints = [
            models.CheckConstraint(check=Q(price__gte=0), name="artwork_price_gte_0"),
            models.CheckConstraint(
                check=(Q(height_cm__isnull=True) | Q(height_cm__gt=0))
                & (Q(width_cm__isnull=True) | Q(width_cm__gt=0))
                & (Q(depth_cm__isnull=True) | Q(depth_cm__gt=0))
                & (Q(weight_kg__isnull=True) | Q(weight_kg__gt=0)),
                name="artwork_medidas_positivas",
            ),
        ]

    def __str__(self):
        return f"{self.title} ({self.artist_id})"


class ArtworkImage(TimeStampedUUIDModel):
    artwork = models.ForeignKey(Artwork, on_delete=models.CASCADE, related_name="images")
    image_url = models.URLField(blank=True)
    image = models.FileField(
        upload_to=UniqueUploadPath("artworks/gallery"), max_length=UPLOAD_PATH_MAX_LENGTH,
        null=True, blank=True,
    )
    order = models.PositiveIntegerField(default=0)

    class Meta:
        ordering = ["order", "created_at"]
        constraints = [
            models.UniqueConstraint(fields=["artwork", "order"], name="uniq_artwork_image_order")
        ]
        indexes = [models.Index(fields=["artwork", "order"])]

    def __str__(self):
        return f"{self.artwork_id} - {self.order}"


# Estados en los que una obra aparece en el catálogo público
PUBLIC_ARTWORK_STATUSES = (Artwork.Status.DISPONIBLE, Artwork.Status.EN_SUBASTA, Artwork.Status.VENDIDA)
