from django.db import transaction
from django.db.models import Avg
from rest_framework import serializers

from apps.artists.models import ArtistProfile
from apps.musicians.models import MusicalWork, MusicGenre, MusicianProfile, MusicianReview
from apps.users.contacto_publico import PublicContactMixin
from utils.media import AUDIO_UPLOAD, IMAGE_UPLOAD, THUMBNAIL_UPLOAD, public_name


class MusicianSocialStatsMixin(serializers.Serializer):
    """is_following, average_rating y reviews_count para la web y la app móvil.

    Los listados los traen anotados desde la consulta (MusicianProfileViewSet.get_queryset), sin
    consultas extra por músico; si el objeto no viene anotado se calculan aquí."""

    is_following = serializers.SerializerMethodField()
    average_rating = serializers.SerializerMethodField()
    reviews_count = serializers.SerializerMethodField()

    def get_is_following(self, obj) -> bool:
        if hasattr(obj, "user_follows"):
            return bool(obj.user_follows)
        request = self.context.get("request")
        if not request or not request.user.is_authenticated:
            return False
        return obj.followers.filter(user=request.user).exists()

    def get_average_rating(self, obj) -> float:
        avg = obj.avg_rating if hasattr(obj, "avg_rating") else obj.reviews.aggregate(avg=Avg("rating"))["avg"]
        return round(float(avg), 1) if avg is not None else 0.0

    def get_reviews_count(self, obj) -> int:
        return obj.reviews_total if hasattr(obj, "reviews_total") else obj.reviews.count()


class MusicGenreSerializer(serializers.ModelSerializer):
    class Meta:
        model = MusicGenre
        fields = ("id", "name", "slug", "description", "icon")
        read_only_fields = ("id", "slug")


class MusicalWorkSerializer(serializers.ModelSerializer):
    class Meta:
        model = MusicalWork
        fields = (
            "id",
            "musician",
            "title",
            "work_type",
            "youtube_url",
            "soundcloud_embed",
            "spotify_track_url",
            "audio_file",
            "thumbnail",
            "description",
            "release_date",
            "views_count",
            "duration_seconds",
            "is_featured",
            "created_at",
            "updated_at",
        )
        read_only_fields = ("id", "musician", "views_count", "created_at", "updated_at")
        extra_kwargs = {"audio_file": {"validators": [AUDIO_UPLOAD]}, "thumbnail": {"validators": [THUMBNAIL_UPLOAD]}}


class MusicalWorkCatalogSerializer(MusicalWorkSerializer):
    """Obra del catálogo público de música: la obra más quién la hizo (nombre, enlace a su perfil y foto)."""

    musician_name = serializers.CharField(source="musician.artistic_name", read_only=True)
    musician_slug = serializers.CharField(source="musician.slug", read_only=True)
    musician_image_url = serializers.SerializerMethodField()

    class Meta(MusicalWorkSerializer.Meta):
        fields = (*MusicalWorkSerializer.Meta.fields, "musician_name", "musician_slug", "musician_image_url")
        read_only_fields = fields

    def get_musician_image_url(self, obj) -> str:
        imagen = obj.musician.profile_image
        if not imagen:
            return ""
        request = self.context.get("request")
        return request.build_absolute_uri(imagen.url) if request else imagen.url


class MusicianProfileSerializer(PublicContactMixin, MusicianSocialStatsMixin, serializers.ModelSerializer):
    genres = MusicGenreSerializer(many=True, read_only=True)
    genre_ids = serializers.PrimaryKeyRelatedField(
        queryset=MusicGenre.objects.all(),
        many=True,
        write_only=True,
        source="genres",
        required=False,
    )
    user_id = serializers.UUIDField(source="user.id", read_only=True)
    works_count = serializers.SerializerMethodField()
    profile_image_url = serializers.SerializerMethodField(read_only=True)
    profile_image = serializers.FileField(write_only=True, required=False, allow_null=True, validators=[IMAGE_UPLOAD])
    artist_profile_id = serializers.SerializerMethodField()
    artist_profile_slug = serializers.SerializerMethodField()

    class Meta:
        model = MusicianProfile
        fields = (
            "id",
            "user_id",
            "artistic_name",
            "slug",
            "aggregation_type",
            "city",
            "region",
            "bio",
            "founding_year",
            "genres",
            "genre_ids",
            "spotify_url",
            "soundcloud_url",
            "apple_music_url",
            "contact",
            "profile_image",
            "profile_image_url",
            "is_verified",
            "is_active",
            "is_following",
            "followers_count",
            "popularity_score",
            "average_rating",
            "reviews_count",
            "works_count",
            "artist_profile_id",
            "artist_profile_slug",
            "created_at",
            "updated_at",
        )
        read_only_fields = (
            "id",
            "user_id",
            "slug",
            "is_verified",
            "followers_count",
            "popularity_score",
            "created_at",
            "updated_at",
        )

    def get_profile_image_url(self, obj):
        if not obj.profile_image:
            return ""
        request = self.context.get("request")
        return request.build_absolute_uri(obj.profile_image.url) if request else obj.profile_image.url

    def get_works_count(self, obj):
        return obj.works.count()

    def _artist_profile(self, obj):
        """El perfil de artista público de la misma persona, si lo tiene (7-dic): el perfil del músico muestra también
        sus obras de arte. Se busca una vez por músico."""
        cache = self.context.setdefault("_artist_profile_by_user", {})
        if obj.user_id not in cache:
            cache[obj.user_id] = (
                ArtistProfile.objects.filter(user_id=obj.user_id, is_public=True).values("id", "slug").first()
            )
        return cache[obj.user_id]

    def get_artist_profile_id(self, obj) -> str | None:
        artist = self._artist_profile(obj)
        return str(artist["id"]) if artist else None

    def get_artist_profile_slug(self, obj) -> str | None:
        artist = self._artist_profile(obj)
        return artist["slug"] if artist else None

    def validate(self, attrs):
        request = self.context.get("request")
        if request and request.method == "POST":
            if MusicianProfile.objects.filter(user=request.user).exists():
                raise serializers.ValidationError(
                    "Ya tienes un perfil de músico registrado."
                )
        return attrs

    @transaction.atomic
    def create(self, validated_data):
        request = self.context["request"]
        genres = validated_data.pop("genres", [])
        slug = MusicianProfile.generate_unique_slug(validated_data["artistic_name"])
        profile = MusicianProfile.objects.create(
            user=request.user, slug=slug, **validated_data
        )
        if genres:
            profile.genres.set(genres)
        return profile

    @transaction.atomic
    def update(self, instance, validated_data):
        genres = validated_data.pop("genres", None)
        for attr, value in validated_data.items():
            setattr(instance, attr, value)
        instance.save()
        if genres is not None:
            instance.genres.set(genres)
        return instance


class MusicianProfileListSerializer(PublicContactMixin, MusicianSocialStatsMixin, serializers.ModelSerializer):
    genres = MusicGenreSerializer(many=True, read_only=True)
    profile_image_url = serializers.SerializerMethodField(read_only=True)

    class Meta:
        model = MusicianProfile
        fields = (
            "id",
            "artistic_name",
            "slug",
            "aggregation_type",
            "city",
            "region",
            "bio",
            "genres",
            "profile_image_url",
            "spotify_url",
            "contact",
            "is_verified",
            "is_following",
            "followers_count",
            "popularity_score",
            "average_rating",
            "reviews_count",
        )

    def get_profile_image_url(self, obj):
        if not obj.profile_image:
            return ""
        request = self.context.get("request")
        return request.build_absolute_uri(obj.profile_image.url) if request else obj.profile_image.url


class MusicianProfileSummarySerializer(serializers.ModelSerializer):
    """Versión compacta del perfil para listas (p. ej. músicos que sigo)."""

    avatar_url = serializers.SerializerMethodField()

    class Meta:
        model = MusicianProfile
        fields = ("id", "slug", "artistic_name", "avatar_url")
        read_only_fields = fields

    def get_avatar_url(self, obj):
        if not obj.profile_image:
            return ""
        request = self.context.get("request")
        return request.build_absolute_uri(obj.profile_image.url) if request else obj.profile_image.url


class MusicianReviewSerializer(serializers.ModelSerializer):
    reviewer_name = serializers.SerializerMethodField()
    is_mine = serializers.SerializerMethodField()

    class Meta:
        model = MusicianReview
        fields = (
            "id",
            "musician",
            "reviewer",
            "reviewer_name",
            "is_mine",
            "rating",
            "comment",
            "created_at",
        )
        read_only_fields = ("id", "musician", "reviewer", "reviewer_name", "is_mine", "created_at")

    def get_reviewer_name(self, obj) -> str:
        # El listado es público: nombre e inicial del apellido, nunca el correo ni el apellido completo
        return public_name(obj.reviewer, fallback="Persona de la comunidad")

    def get_is_mine(self, obj) -> bool:
        request = self.context.get("request")
        return bool(request and request.user.is_authenticated and obj.reviewer_id == request.user.id)

    def validate(self, attrs):
        request = self.context.get("request")
        musician = self.context.get("musician")
        if musician and request:
            if musician.user_id == request.user.id:
                raise serializers.ValidationError(
                    "No puedes reseñar tu propio perfil."
                )
            if MusicianReview.objects.filter(
                musician=musician, reviewer=request.user
            ).exists():
                raise serializers.ValidationError(
                    "Ya dejaste una reseña para este músico."
                )
        return attrs

    def create(self, validated_data):
        request = self.context["request"]
        musician = self.context["musician"]
        return MusicianReview.objects.create(
            musician=musician, reviewer=request.user, **validated_data
        )


class RecommendedMusicianSerializer(MusicianProfileSummarySerializer):
    """El músico de una tarjeta de «Música recomendada para ti» (V-0033): lo que necesita para el enlace al perfil, el
    género y «Seguir». `is_following` sale del conjunto que la vista calcula una vez (`context["seguidos"]`)."""

    genres = serializers.SerializerMethodField()
    is_following = serializers.SerializerMethodField()

    class Meta(MusicianProfileSummarySerializer.Meta):
        fields = (*MusicianProfileSummarySerializer.Meta.fields, "genres", "followers_count", "is_following")
        read_only_fields = fields

    def get_genres(self, obj) -> list[str]:
        return [genre.name for genre in obj.genres.all()]

    def get_is_following(self, obj) -> bool:
        return obj.id in self.context.get("seguidos", ())


class RecommendedMusicSerializer(MusicalWorkSerializer):
    """Un tema recomendado, con su músico (V-0033)."""

    musician = RecommendedMusicianSerializer(read_only=True)

    class Meta(MusicalWorkSerializer.Meta):
        read_only_fields = MusicalWorkSerializer.Meta.fields
