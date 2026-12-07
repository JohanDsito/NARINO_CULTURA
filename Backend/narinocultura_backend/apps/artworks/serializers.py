from decimal import Decimal

from rest_framework import serializers

from apps.artworks.models import Artwork, ArtworkImage, Category
from utils.media import IMAGE_UPLOAD


class CategorySerializer(serializers.ModelSerializer):
    class Meta:
        model = Category
        fields = ("id", "name", "slug", "description")


class ArtworkImageSerializer(serializers.ModelSerializer):
    image_url = serializers.SerializerMethodField(read_only=True)
    image = serializers.FileField(write_only=True, required=False, allow_null=True, validators=[IMAGE_UPLOAD])

    class Meta:
        model = ArtworkImage
        fields = ("id", "image_url", "image", "order")
        read_only_fields = ("id",)

    def get_image_url(self, obj):
        if obj.image:
            request = self.context.get("request")
            url = obj.image.url
            return request.build_absolute_uri(url) if request else url
        return obj.image_url or ""


class ArtworkSerializer(serializers.ModelSerializer):
    artist_slug = serializers.CharField(source="artist.slug", read_only=True)
    artist_name = serializers.CharField(source="artist.artistic_name", read_only=True)
    images = ArtworkImageSerializer(many=True, required=False)
    main_image_url = serializers.SerializerMethodField(read_only=True)
    main_image = serializers.FileField(write_only=True, required=False, allow_null=True, validators=[IMAGE_UPLOAD])
    category_detail = CategorySerializer(source="category", read_only=True)

    class Meta:
        model = Artwork
        fields = (
            "id",
            "artist",
            "artist_slug",
            "artist_name",
            "title",
            "description",
            "technique",
            "dimensions",
            "height_cm",
            "width_cm",
            "depth_cm",
            "weight_kg",
            "is_fragile",
            "material",
            "price",
            "category",
            "category_detail",
            "status",
            "main_image",
            "main_image_url",
            "ai_tags",
            "ai_description",
            "views_count",
            "is_pilot_test",
            "images",
            "created_at",
            "updated_at",
        )
        read_only_fields = (
            "id",
            "artist",
            "status",
            "ai_tags",
            "ai_description",
            "views_count",
            "is_pilot_test",
            "created_at",
            "updated_at",
        )

    def to_representation(self, instance):
        """La descripción sugerida con IA es un borrador de quien hizo la obra (#S2): solo lo ve su artista, que decide
        si la usa. En público la obra muestra únicamente la descripción del artista."""
        data = super().to_representation(instance)
        request = self.context.get("request")
        user = getattr(request, "user", None)
        es_su_artista = bool(user and user.is_authenticated and instance.artist.user_id == user.id)
        if not es_su_artista:
            data["ai_description"] = ""
        return data

    def get_main_image_url(self, obj):
        if obj.main_image:
            request = self.context.get("request")
            url = obj.main_image.url
            return request.build_absolute_uri(url) if request else url
        return obj.main_image_url or ""

    def validate_price(self, value):
        if value < 0:
            raise serializers.ValidationError("El precio no puede ser negativo.")
        return value

    def validate(self, attrs):
        """V-0037: las medidas son opcionales y positivas. Si llegan, `dimensions` se arma con ellas («60 × 40 × 3 cm»).
        Si no llegan, o llegan vacías, `dimensions` queda como estaba: el texto libre de una obra vieja no se pierde."""
        medidas = ("height_cm", "width_cm", "depth_cm", "weight_kg")
        for campo in medidas:
            if attrs.get(campo) is not None and attrs[campo] <= 0:
                raise serializers.ValidationError({campo: "Debe ser mayor que 0."})
        if any(campo in attrs for campo in medidas[:3]):
            actual = {c: attrs.get(c, getattr(self.instance, c, None)) for c in medidas[:3]}
            partes = [_cifra(v) for v in actual.values() if v is not None]
            if partes:
                attrs["dimensions"] = f"{' × '.join(partes)} cm"
        return attrs

    def create(self, validated_data):
        images_data = validated_data.pop("images", [])
        artwork = Artwork.objects.create(**validated_data)
        for image in images_data:
            ArtworkImage.objects.create(artwork=artwork, **image)
        return artwork

    def update(self, instance, validated_data):
        images_data = validated_data.pop("images", None)
        for attr, val in validated_data.items():
            setattr(instance, attr, val)
        instance.save()
        if images_data is not None:
            instance.images.all().delete()
            for image in images_data:
                ArtworkImage.objects.create(artwork=instance, **image)
        return instance


def _cifra(valor) -> str:
    """60.0 y 100 → «60» y «100»; 12.50 → «12,5» (coma decimal, como se escribe en Colombia)."""
    cifra = Decimal(valor)
    cifra = cifra.quantize(Decimal(1)) if cifra == cifra.to_integral_value() else cifra.normalize()
    return f"{cifra:f}".replace(".", ",")


class ArtworkAIEnhanceSerializer(serializers.Serializer):
    regenerate_description = serializers.BooleanField(default=False)


class ArtworkAISuggestionSerializer(serializers.Serializer):
    """Qué hace el artista con la descripción sugerida: usarla como la suya o descartarla."""

    accept = serializers.BooleanField()
