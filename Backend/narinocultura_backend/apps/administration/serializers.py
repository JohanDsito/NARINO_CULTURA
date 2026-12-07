from rest_framework import serializers

from apps.administration.models import AuditLog
from apps.artworks.models import Artwork
from apps.users.models import User
from apps.users.serializers import EMAIL_IN_USE_MESSAGE
from utils.phone import validate_optional_phone

# V-0037 (G): los Términos prometen que al suspender una cuenta se le avisa la razón
RAZON_DE_LA_SUSPENSION = "Escribe la razón de la suspensión: se la enviamos por correo a la persona."

class AdminUserSerializer(serializers.ModelSerializer):
    avatar_url = serializers.SerializerMethodField(read_only=True)
    bids_blocked = serializers.BooleanField(read_only=True)
    # Solo al suspender: no se guarda en la cuenta, va en el correo que se le manda (y queda en su registro)
    suspension_reason = serializers.CharField(write_only=True, required=False, allow_blank=True, max_length=500)

    class Meta:
        model = User
        fields = (
            "id",
            "email",
            "first_name",
            "last_name",
            "role",
            "is_active",
            "is_verified",
            "phone",
            "avatar_url",
            "created_at",
            "last_login",
            "unpaid_auction_wins",
            "bids_blocked",
            "suspension_reason",
        )
        read_only_fields = ("id", "email", "created_at", "last_login", "unpaid_auction_wins", "bids_blocked")

    def validate_phone(self, value):
        return validate_optional_phone(value)

    def validate(self, attrs):
        attrs["suspension_reason"] = attrs.get("suspension_reason", "").strip()
        if self.suspende(attrs) and not attrs["suspension_reason"]:
            raise serializers.ValidationError({"suspension_reason": RAZON_DE_LA_SUSPENSION})
        return attrs

    def suspende(self, attrs) -> bool:
        """`True` si el cambio deja inactiva una cuenta que estaba activa."""
        return attrs.get("is_active") is False and self.instance is not None and self.instance.is_active

    def get_avatar_url(self, obj):
        if not obj.avatar:
            return ""
        request = self.context.get("request")
        return request.build_absolute_uri(obj.avatar.url) if request else obj.avatar.url


class AdminCreateUserSerializer(serializers.Serializer):
    email = serializers.EmailField()
    first_name = serializers.CharField(max_length=150)
    last_name = serializers.CharField(max_length=150)
    role = serializers.ChoiceField(choices=User.Role.choices)
    phone = serializers.CharField(max_length=30, required=False, allow_blank=True, default="")

    def validate_phone(self, value):
        return validate_optional_phone(value)

    def validate_email(self, value):
        if User.objects.filter(email__iexact=value).exists():
            raise serializers.ValidationError(EMAIL_IN_USE_MESSAGE)
        return value


class AuditLogSerializer(serializers.ModelSerializer):
    action_label = serializers.CharField(source="get_action_display", read_only=True)

    class Meta:
        model = AuditLog
        fields = (
            "id", "created_at", "actor_email", "action", "action_label", "target_type", "target_id", "target_label",
            "changes", "detail",
        )
        read_only_fields = fields


class ArtworkModerationSerializer(serializers.Serializer):
    status = serializers.ChoiceField(choices=Artwork.Status.choices)
    reason = serializers.CharField(required=False, allow_blank=True, max_length=500)

    def validate_status(self, value):
        if value not in {Artwork.Status.DISPONIBLE, Artwork.Status.INACTIVA}:
            raise serializers.ValidationError("El estado permitido para moderación es DISPONIBLE o INACTIVA.")
        return value

