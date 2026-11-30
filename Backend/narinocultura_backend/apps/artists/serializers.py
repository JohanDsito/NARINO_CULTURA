from rest_framework import serializers

from apps.artists.models import ArtistProfile, Follow, PortfolioItem
from apps.artworks.models import PUBLIC_ARTWORK_STATUSES
from utils.media import sniff_image_type, sniff_video_type, stored_file_url

MB = 1024 * 1024
PORTFOLIO_IMAGE_MAX_BYTES = 10 * MB
PORTFOLIO_VIDEO_MAX_BYTES = 50 * MB
PORTFOLIO_MAX_ITEMS = 30


class ArtistProfileSerializer(serializers.ModelSerializer):
    user_id = serializers.UUIDField(source="user.id", read_only=True)
    profile_image_url = serializers.SerializerMethodField(read_only=True)
    profile_image = serializers.FileField(write_only=True, required=False, allow_null=True)
    following_count = serializers.SerializerMethodField(read_only=True)
    is_following = serializers.SerializerMethodField()
    artworks_count = serializers.SerializerMethodField()

    class Meta:
        model = ArtistProfile
        fields = (
            "id",
            "user_id",
            "slug",
            "artistic_name",
            "bio",
            "trajectory",
            "discipline",
            "city",
            "website_url",
            "instagram_url",
            "facebook_url",
            "tiktok_url",
            "profile_image",
            "profile_image_url",
            "followers_count",
            "following_count",
            "is_following",
            "artworks_count",
            "is_public",
            "created_at",
            "updated_at",
        )
        read_only_fields = ("id", "user_id", "slug", "followers_count", "created_at", "updated_at")

    def get_profile_image_url(self, obj):
        if not obj.profile_image:
            return ""
        request = self.context.get("request")
        return request.build_absolute_uri(obj.profile_image.url) if request else obj.profile_image.url

    # Los tres campos vienen anotados desde ArtistProfileViewSet.get_queryset (sin consultas por
    # artista); si el objeto no viene anotado (p. ej. al crearlo) se calculan aquí.
    def get_following_count(self, obj) -> int:
        if hasattr(obj, "following_total"):
            return obj.following_total
        return Follow.objects.filter(follower=obj.user).count()

    def get_is_following(self, obj) -> bool:
        if hasattr(obj, "user_follows"):
            return bool(obj.user_follows)
        request = self.context.get("request")
        if not request or not request.user.is_authenticated:
            return False
        return Follow.objects.filter(follower=request.user, artist=obj).exists()

    def get_artworks_count(self, obj) -> int:
        if hasattr(obj, "artworks_total"):
            return obj.artworks_total
        return obj.artworks.filter(status__in=PUBLIC_ARTWORK_STATUSES).count()

    def validate(self, attrs):
        request = self.context.get("request")
        if request and request.method == "POST":
            if getattr(request.user, "role", None) != "ARTISTA":
                raise serializers.ValidationError("Solo un usuario con rol ARTISTA puede crear perfil.")
            if ArtistProfile.objects.filter(user=request.user).exists():
                raise serializers.ValidationError("Este usuario ya tiene un perfil de artista.")
        return attrs

    def create(self, validated_data):
        request = self.context["request"]
        slug = ArtistProfile.generate_unique_slug(validated_data["artistic_name"])
        return ArtistProfile.objects.create(user=request.user, slug=slug, **validated_data)


class ArtistProfileSummarySerializer(serializers.ModelSerializer):
    """Versión compacta del perfil para listas (p. ej. artistas que sigo)."""

    avatar_url = serializers.SerializerMethodField()

    class Meta:
        model = ArtistProfile
        fields = ("id", "slug", "artistic_name", "avatar_url")
        read_only_fields = fields

    def get_avatar_url(self, obj):
        if not obj.profile_image:
            return ""
        request = self.context.get("request")
        return request.build_absolute_uri(obj.profile_image.url) if request else obj.profile_image.url


class FollowSerializer(serializers.ModelSerializer):
    class Meta:
        model = Follow
        fields = ("id", "follower", "artist", "created_at")
        read_only_fields = ("id", "follower", "artist", "created_at")


class PortfolioItemSerializer(serializers.ModelSerializer):
    """Elemento del portafolio multimedia (#70). El archivo llega en `file` y su tipo (imagen o video) se decide por
    sus primeros bytes, no por lo que diga el cliente."""

    file = serializers.FileField(write_only=True, required=False)
    media_url = serializers.SerializerMethodField()

    class Meta:
        model = PortfolioItem
        fields = ("id", "kind", "title", "description", "position", "file", "media_url", "created_at", "updated_at")
        read_only_fields = ("id", "kind", "position", "created_at", "updated_at")

    def get_media_url(self, obj) -> str:
        return stored_file_url(obj.file) if obj.file else ""

    def validate_file(self, upload):
        head = upload.read(16)
        upload.seek(0)
        if sniff_image_type(head):
            kind, limit, name = PortfolioItem.Kind.IMAGEN, PORTFOLIO_IMAGE_MAX_BYTES, "La imagen"
        elif sniff_video_type(head):
            kind, limit, name = PortfolioItem.Kind.VIDEO, PORTFOLIO_VIDEO_MAX_BYTES, "El video"
        else:
            raise serializers.ValidationError(
                "El archivo debe ser una imagen (JPEG, PNG, WebP o HEIC) o un video (MP4, MOV o WebM)."
            )
        if upload.size > limit:
            raise serializers.ValidationError(f"{name} no puede pesar más de {limit // MB} MB.")
        return kind, upload

    def validate(self, attrs):
        if self.instance is None and "file" not in attrs:
            raise serializers.ValidationError({"file": "Sube una imagen o un video."})
        return attrs

    @staticmethod
    def _apply_file(item, kind_and_upload):
        # Cada elemento usa solo el campo de su tipo: al cambiar de imagen a video (o al revés) se vacía el otro, y
        # register_file_cleanup borra el archivo anterior del almacenamiento al confirmar la transacción
        kind, upload = kind_and_upload
        item.kind = kind
        if kind == PortfolioItem.Kind.VIDEO:
            item.video, item.image = upload, ""
        else:
            item.image, item.video = upload, ""

    def create(self, validated_data):
        item = PortfolioItem(**{key: value for key, value in validated_data.items() if key != "file"})
        self._apply_file(item, validated_data["file"])
        item.save()
        return item

    def update(self, instance, validated_data):
        kind_and_upload = validated_data.pop("file", None)
        for key, value in validated_data.items():
            setattr(instance, key, value)
        if kind_and_upload is not None:
            self._apply_file(instance, kind_and_upload)
        instance.save()
        return instance

