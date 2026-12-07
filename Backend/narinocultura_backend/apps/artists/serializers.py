import re

from django.db import transaction
from rest_framework import serializers

from apps.artists.models import ArtistProfile, ArtistService, Follow, PayoutAccount, PortfolioItem, WorkshopMember
from apps.artworks.models import PUBLIC_ARTWORK_STATUSES
from apps.musicians.models import MusicianProfile
from apps.users.contacto_publico import PublicContactMixin
from utils.media import (
    IMAGE_UPLOAD,
    PORTFOLIO_WRONG_TYPE,
    VIDEO,
    VIDEO_UPLOAD,
    check_upload,
    stored_file_url,
)

PORTFOLIO_MAX_ITEMS = 30
SERVICES_MAX = 10
MEMBERS_MAX = 30
MEMBERS_ONLY_WORKSHOP = "Solo un taller o agrupación puede listar colaboradores."
MEMBER_NOT_FOUND = "No hay un perfil público con ese enlace."
MEMBER_IS_SELF = "El taller no puede listarse a sí mismo como colaborador."


class WorkshopMemberSerializer(serializers.ModelSerializer):
    """Colaborador de un taller (RF41). Se escribe con el slug del perfil del colaborador, si lo tiene."""

    artist_slug = serializers.SlugField(write_only=True, required=False, allow_blank=True, max_length=120)
    artist = serializers.SerializerMethodField()

    class Meta:
        model = WorkshopMember
        fields = ("name", "trade", "artist_slug", "artist")

    def get_artist(self, obj):
        linked = obj.member_artist
        if linked is None or not linked.is_public:
            return None
        return {"slug": linked.slug, "artistic_name": linked.artistic_name}

    def validate_artist_slug(self, value):
        if not value:
            return None
        linked = ArtistProfile.objects.filter(slug=value, is_public=True).first()
        if linked is None:
            raise serializers.ValidationError(MEMBER_NOT_FOUND)
        return linked


class ArtistProfileSerializer(PublicContactMixin, serializers.ModelSerializer):
    user_id = serializers.UUIDField(source="user.id", read_only=True)
    # RF42: se escriben como lista de nombres y se leen igual (ver to_representation)
    services = serializers.ListField(
        child=serializers.CharField(max_length=60), required=False, write_only=True, max_length=SERVICES_MAX
    )
    members = WorkshopMemberSerializer(many=True, required=False, max_length=MEMBERS_MAX)
    profile_image_url = serializers.SerializerMethodField(read_only=True)
    profile_image = serializers.FileField(write_only=True, required=False, allow_null=True, validators=[IMAGE_UPLOAD])
    following_count = serializers.SerializerMethodField(read_only=True)
    is_following = serializers.SerializerMethodField()
    artworks_count = serializers.SerializerMethodField()
    musician_slug = serializers.SerializerMethodField()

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
            "profile_type",
            "contact",
            "services",
            "members",
            "is_endorsed",
            "endorsed_at",
            "profile_image",
            "profile_image_url",
            "followers_count",
            "following_count",
            "is_following",
            "artworks_count",
            "musician_slug",
            "is_public",
            "created_at",
            "updated_at",
        )
        read_only_fields = (
            "id", "user_id", "slug", "followers_count", "is_endorsed", "endorsed_at", "created_at", "updated_at"
        )

    def to_representation(self, instance):
        data = super().to_representation(instance)
        data["services"] = [service.name for service in instance.services.all()]
        return data

    def validate_services(self, value):
        # Sin repetidos (sin distinguir mayúsculas), en el orden en que se escribieron
        seen, names = set(), []
        for name in value:
            if name.casefold() not in seen:
                seen.add(name.casefold())
                names.append(name)
        return names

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
        return obj.artworks.filter(status__in=PUBLIC_ARTWORK_STATUSES, is_pilot_test=False).count()

    def get_musician_slug(self, obj) -> str:
        """El perfil de músico activo de la misma persona, si lo tiene (7-dic): su perfil público muestra también sus
        obras musicales. Viene anotado desde ArtistProfileViewSet; si no, se busca aquí."""
        if hasattr(obj, "musician_slug_ann"):
            return obj.musician_slug_ann or ""
        return (
            MusicianProfile.objects.filter(user_id=obj.user_id, is_active=True).values_list("slug", flat=True).first()
            or ""
        )

    def validate(self, attrs):
        request = self.context.get("request")
        if request and request.method == "POST":
            if getattr(request.user, "role", None) != "ARTISTA":
                raise serializers.ValidationError("Solo un usuario con rol ARTISTA puede crear perfil.")
            if ArtistProfile.objects.filter(user=request.user).exists():
                raise serializers.ValidationError("Este usuario ya tiene un perfil de artista.")
        profile_type = attrs.get("profile_type", getattr(self.instance, "profile_type", ArtistProfile.ProfileType.INDIVIDUAL))
        members = attrs.get("members") or []
        if members and profile_type != ArtistProfile.ProfileType.TALLER:
            raise serializers.ValidationError({"members": MEMBERS_ONLY_WORKSHOP})
        if self.instance is not None and any(m.get("artist_slug") == self.instance for m in members):
            raise serializers.ValidationError({"members": MEMBER_IS_SELF})
        return attrs

    @transaction.atomic
    def create(self, validated_data):
        request = self.context["request"]
        services, members = validated_data.pop("services", None), validated_data.pop("members", None)
        slug = ArtistProfile.generate_unique_slug(validated_data["artistic_name"])
        profile = ArtistProfile.objects.create(user=request.user, slug=slug, **validated_data)
        self._save_children(profile, services, members)
        return profile

    @transaction.atomic
    def update(self, instance, validated_data):
        services, members = validated_data.pop("services", None), validated_data.pop("members", None)
        profile = super().update(instance, validated_data)
        if profile.profile_type == ArtistProfile.ProfileType.INDIVIDUAL:
            # Un creador individual no lista colaboradores: al dejar de ser taller se quitan
            members = []
        self._save_children(profile, services, members)
        return profile

    @staticmethod
    def _save_children(profile, services, members):
        """Reemplaza los oficios y los colaboradores que vinieron en la petición; lo que no vino no se toca."""
        if services is not None:
            profile.services.all().delete()
            ArtistService.objects.bulk_create(
                ArtistService(artist=profile, name=name, position=i) for i, name in enumerate(services)
            )
        if members is not None:
            profile.members.all().delete()
            WorkshopMember.objects.bulk_create(
                WorkshopMember(
                    workshop=profile, name=m["name"], trade=m["trade"], member_artist=m.get("artist_slug"), position=i
                )
                for i, m in enumerate(members)
            )
        # Los prefetch del queryset quedan viejos tras reemplazar los hijos
        getattr(profile, "_prefetched_objects_cache", {}).clear()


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
        rule, _ = check_upload(upload, IMAGE_UPLOAD, VIDEO_UPLOAD, wrong_type=PORTFOLIO_WRONG_TYPE)
        kind = PortfolioItem.Kind.VIDEO if rule.kind is VIDEO else PortfolioItem.Kind.IMAGEN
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



class PayoutAccountSerializer(serializers.ModelSerializer):
    """Datos de pago del artista (#480): titular, documento y una cuenta bancaria o un Nequi. Al elegir un medio, los
    datos del otro se borran: así no queda guardado un número que el artista ya no usa."""

    holder_name = serializers.CharField(
        max_length=120,
        error_messages={"blank": "Escribe el nombre del titular.", "required": "Escribe el nombre del titular."},
    )
    # Sin el tope de largo del modelo: `validate` revisa el formato con su propio mensaje
    account_number = serializers.CharField(required=False, allow_blank=True, default="")
    nequi_phone = serializers.CharField(required=False, allow_blank=True, default="")

    class Meta:
        model = PayoutAccount
        fields = (
            "holder_name",
            "document_type",
            "document_number",
            "method",
            "bank_name",
            "account_type",
            "account_number",
            "nequi_phone",
            "updated_at",
        )
        read_only_fields = ("updated_at",)

    def validate_document_number(self, value):
        value = value.strip()
        if not re.fullmatch(r"[0-9A-Za-z-]{5,20}", value):
            raise serializers.ValidationError("Escribe el número de documento sin espacios ni puntos (5 a 20 caracteres).")
        return value

    def validate(self, attrs):
        if attrs["method"] == PayoutAccount.Method.BANCO:
            errors = {}
            if not attrs.get("bank_name", "").strip():
                errors["bank_name"] = "Escribe el banco."
            if not attrs.get("account_type"):
                errors["account_type"] = "Elige si la cuenta es de ahorros o corriente."
            if not re.fullmatch(r"\d{6,20}", attrs.get("account_number", "").strip()):
                errors["account_number"] = "Escribe el número de cuenta, solo dígitos (6 a 20)."
            if errors:
                raise serializers.ValidationError(errors)
            attrs.update(bank_name=attrs["bank_name"].strip(), account_number=attrs["account_number"].strip(), nequi_phone="")
        else:
            if not re.fullmatch(r"3\d{9}", attrs.get("nequi_phone", "").strip()):
                raise serializers.ValidationError({"nequi_phone": "Escribe el celular de Nequi: 10 dígitos, empieza por 3."})
            attrs.update(nequi_phone=attrs["nequi_phone"].strip(), bank_name="", account_type="", account_number="")
        return attrs
