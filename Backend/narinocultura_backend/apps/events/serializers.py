from django.core.validators import URLValidator
from drf_spectacular.utils import extend_schema_field
from rest_framework import serializers

from apps.events.models import Event, EventRegistration
from apps.events.signals import release_legacy_flyer
from apps.users.public_contact import public_contact
from services import llm
from services.event_service import EventService
from utils.media import FLYER_UPLOAD, check_upload, stored_file_url


def read_flyer_upload(upload) -> llm.Image:
    """Valida el afiche subido (JPEG, PNG, WebP o HEIC de hasta 5 MB) y lo devuelve leído."""
    _, mime_type = check_upload(upload, FLYER_UPLOAD)
    return llm.Image(mime_type=mime_type, data=upload.read())


class OrganizerContactSerializer(serializers.Serializer):
    website_url = serializers.CharField()
    instagram_url = serializers.CharField()
    facebook_url = serializers.CharField()
    tiktok_url = serializers.CharField()
    youtube_url = serializers.CharField()
    phone = serializers.CharField()


class UserBasicSerializer(serializers.Serializer):
    """Datos públicos del organizador. Sin correo: la agenda es pública (Ley 1581 de 2012)."""
    id = serializers.UUIDField()
    first_name = serializers.CharField()
    last_name = serializers.CharField()
    # #512: enlaces y teléfono que el organizador decidió publicar (o los de su perfil artístico); null si no hay
    contact = serializers.SerializerMethodField()

    @extend_schema_field(OrganizerContactSerializer(allow_null=True))
    def get_contact(self, user):
        return public_contact(user)


class EventSerializer(serializers.ModelSerializer):
    organizer = UserBasicSerializer(read_only=True)
    is_registered = serializers.SerializerMethodField()
    # Archivo opcional (multipart): se guarda en Event.flyer y image_url entrega su URL
    flyer = serializers.FileField(write_only=True, required=False)
    # Solo http(s): el enlace se abre desde los clientes y no debe admitir ftp:// ni otros esquemas
    ticket_url = serializers.URLField(
        max_length=500, required=False, allow_blank=True, validators=[URLValidator(schemes=["http", "https"])]
    )

    class Meta:
        model = Event
        fields = (
            "id",
            "organizer",
            "title",
            "description",
            "event_type",
            "start_date",
            "end_date",
            "location",
            "latitude",
            "longitude",
            "image_url",
            "ticket_url",
            "flyer",
            "is_published",
            "is_registered",
            "created_at",
            "updated_at",
        )
        read_only_fields = ("id", "organizer", "created_at", "updated_at")

    def validate_flyer(self, upload):
        return read_flyer_upload(upload)

    def update(self, instance, validated_data):
        flyer = validated_data.pop("flyer", None)
        if flyer is not None:
            # El archivo nuevo reemplaza a la imagen anterior; el anterior se borra del almacenamiento
            validated_data["flyer"] = EventService.flyer_file(flyer)
            validated_data["image_url"] = ""
        elif validated_data.get("image_url"):
            if instance.flyer and validated_data["image_url"] == stored_file_url(instance.flyer):
                # El cliente reenvía la URL que recibió del archivo: no es un cambio y no debe borrarlo
                validated_data.pop("image_url")
            else:
                validated_data["flyer"] = ""
        previous_url = instance.image_url
        event = super().update(instance, validated_data)
        if event.image_url != previous_url:
            # El afiche legado que dejó de usarse se borra del almacenamiento (si ningún otro evento lo usa)
            release_legacy_flyer(previous_url)
        return event

    def to_representation(self, instance):
        data = super().to_representation(instance)
        # La API sigue entregando una sola URL: la del archivo subido o, si no hay, la externa
        if instance.flyer:
            data["image_url"] = stored_file_url(instance.flyer)
        return data

    def get_is_registered(self, obj) -> bool:
        # Anotado en EventViewSet.get_queryset; si el evento no viene anotado se consulta aquí
        if hasattr(obj, "user_registered"):
            return bool(obj.user_registered)
        request = self.context.get("request")
        if not request or not request.user.is_authenticated:
            return False
        return EventRegistration.objects.filter(event=obj, user=request.user).exists()

    def validate(self, attrs):
        request = self.context.get("request")
        start = attrs.get("start_date") or getattr(self.instance, "start_date", None)
        end = attrs.get("end_date") or getattr(self.instance, "end_date", None)
        if start and end and end < start:
            raise serializers.ValidationError("La fecha fin no puede ser anterior a la fecha inicio.")

        if request and getattr(request.user, "role", None) == "ARTISTA":
            # Un evento ya aprobado no vuelve a moderarse: el artista lo edita solo mientras está en revisión
            # (igual que una subasta). Antes la edición de un evento publicado caía en el error de "publicar".
            if self.instance is not None and self.instance.is_published:
                raise serializers.ValidationError("Solo puedes editar tus eventos mientras están en revisión.")
            if attrs.get("is_published"):
                raise serializers.ValidationError(
                    {"is_published": "Los artistas no pueden publicar eventos directamente."}
                )
        return attrs


class EventRegistrationSerializer(serializers.ModelSerializer):
    class Meta:
        model = EventRegistration
        fields = ("id", "event", "user", "created_at")
        read_only_fields = fields


class EventFlyerExtractSerializer(serializers.Serializer):
    image_url = serializers.URLField(required=False, allow_blank=True)
    flyer = serializers.FileField(required=False)
    flyer_text = serializers.CharField(required=False, allow_blank=True)
    create_draft = serializers.BooleanField(default=False)

    def validate_flyer(self, upload):
        return read_flyer_upload(upload)

    def validate(self, attrs):
        image_url = attrs.get("image_url", "").strip()
        flyer_text = attrs.get("flyer_text", "").strip()

        if not image_url and not flyer_text and not attrs.get("flyer"):
            raise serializers.ValidationError(
                "Debes enviar el afiche (archivo o URL) o el texto del afiche."
            )
        return attrs


class EventFlyerExtractionResultSerializer(serializers.Serializer):
    title = serializers.CharField(allow_blank=True)
    description = serializers.CharField(allow_blank=True)
    event_type = serializers.CharField(allow_blank=True)
    start_date = serializers.DateTimeField(allow_null=True)
    end_date = serializers.DateTimeField(allow_null=True)
    location = serializers.CharField(allow_blank=True)
    image_url = serializers.URLField(allow_blank=True)
    is_published = serializers.BooleanField()
    source = serializers.CharField()
    raw_text = serializers.CharField(allow_blank=True)

