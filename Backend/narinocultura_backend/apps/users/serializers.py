from django.contrib.auth import authenticate
from django.contrib.auth.models import update_last_login
from django.contrib.auth.password_validation import validate_password
from django.core.exceptions import ValidationError as DjangoValidationError
from rest_framework import serializers
from rest_framework.exceptions import APIException
from rest_framework.validators import UniqueValidator
from rest_framework_simplejwt import settings as jwt_settings
from rest_framework_simplejwt.tokens import RefreshToken

from apps.users.models import User
from services import aceptacion_legal
from utils.media import IMAGE_UPLOAD
from utils.phone import validate_optional_phone

EMAIL_NOT_VERIFIED_MESSAGE = "Debe verificar su email antes de iniciar sesión."


class EmailNotVerifiedError(APIException):
    """400 con el mensaje de siempre en non_field_errors (la 1.4.1 lo lee) y un código estable para los clientes."""

    status_code = 400
    default_code = "email_not_verified"

    def __init__(self):
        super().__init__({"non_field_errors": [EMAIL_NOT_VERIFIED_MESSAGE], "code": self.default_code})


PRIVACY_REQUIRED_MESSAGE = "Actualiza la app para registrarte: falta aceptar la política de privacidad."
LAST_NAME_REQUIRED_MESSAGE = "Actualiza la app para registrarte: falta el apellido."
FIRST_NAME_REQUIRED_MESSAGE = "Actualiza la app para registrarte: falta el nombre."
# Mismo texto que el panel de administración y que muestran la web y la app. Sin esto, la restricción `unique` del
# modelo devolvía el mensaje por defecto de Django: «Ya existe un/a user con este/a email».
EMAIL_IN_USE_MESSAGE = "Ya existe un usuario con este correo."


class RegisterSerializer(serializers.ModelSerializer):
    # Sin distinguir mayúsculas: «Ana@x.co» y «ana@x.co» son la misma persona
    email = serializers.EmailField(
        max_length=254,
        validators=[UniqueValidator(queryset=User.objects.all(), lookup="iexact", message=EMAIL_IN_USE_MESSAGE)],
    )
    password = serializers.CharField(write_only=True)
    # Nombre y apellido: obligatorios y de 2 caracteres como mínimo. Las apps que no los envían reciben el aviso
    # de actualizar, igual que con la política de privacidad
    first_name = serializers.CharField(
        min_length=2,
        max_length=150,
        error_messages={
            "required": FIRST_NAME_REQUIRED_MESSAGE,
            "null": FIRST_NAME_REQUIRED_MESSAGE,
            "blank": "El nombre debe tener al menos 2 caracteres.",
            "min_length": "El nombre debe tener al menos 2 caracteres.",
        },
    )
    last_name = serializers.CharField(
        min_length=2,
        max_length=150,
        error_messages={
            "required": LAST_NAME_REQUIRED_MESSAGE,
            "null": LAST_NAME_REQUIRED_MESSAGE,
            "blank": "El apellido debe tener al menos 2 caracteres.",
            "min_length": "El apellido debe tener al menos 2 caracteres.",
        },
    )
    # Consentimiento expreso: sin él no se crea la cuenta (la casilla de los clientes no basta, la API lo exige)
    # El mensaje sirve también a las apps ya publicadas (1.4.0), que no envían el campo: les dice qué hacer
    accept_privacy_policy = serializers.BooleanField(
        write_only=True,
        error_messages={"required": PRIVACY_REQUIRED_MESSAGE, "null": PRIVACY_REQUIRED_MESSAGE},
    )
    # V-0037 (G): la casilla aparte de los Términos. Opcional para no romper el registro de las apps ya publicadas:
    # sin ella, la cuenta los acepta en la pantalla «Actualizamos los términos y la política» antes de comprar o vender
    accept_terms = serializers.BooleanField(write_only=True, required=False, default=False)

    class Meta:
        model = User
        fields = ("email", "password", "first_name", "last_name", "role", "phone", "accept_privacy_policy",
                  "accept_terms")

    def validate_accept_privacy_policy(self, value):
        if value is not True:
            raise serializers.ValidationError(PRIVACY_REQUIRED_MESSAGE)
        return value

    def validate(self, attrs):
        # Con un usuario provisional, para que la similitud con el correo y el nombre también cuente
        candidate = User(email=attrs.get("email", ""), first_name=attrs.get("first_name", ""), last_name=attrs.get("last_name", ""))
        try:
            validate_password(attrs["password"], user=candidate)
        except DjangoValidationError as exc:
            raise serializers.ValidationError({"password": list(exc.messages)}) from exc
        return attrs

    def validate_phone(self, value):
        return validate_optional_phone(value)

    def validate_role(self, value):
        roles = {c for c, _ in User.Role.choices}
        if value not in roles:
            raise serializers.ValidationError("Rol inválido.")
        self_registerable = {User.Role.ARTISTA, User.Role.COMPRADOR}
        if value not in self_registerable:
            raise serializers.ValidationError("Este rol solo puede ser asignado por un administrador.")
        return value

    def create(self, validated_data):
        password = validated_data.pop("password")
        validated_data.pop("accept_privacy_policy")
        terminos = validated_data.pop("accept_terms")
        return User.objects.create_user(
            password=password,
            **aceptacion_legal.campos(privacidad=True, terminos=terminos),
            **validated_data,
        )


class EmailVerificationSerializer(serializers.Serializer):
    token = serializers.CharField()


class ResendVerificationSerializer(serializers.Serializer):
    email = serializers.EmailField()


class LoginSerializer(serializers.Serializer):
    email = serializers.EmailField()
    password = serializers.CharField(write_only=True)

    def validate(self, attrs):
        user = authenticate(
            request=self.context.get("request"),
            email=attrs.get("email"),
            password=attrs.get("password"),
        )
        if not user:
            raise serializers.ValidationError("Credenciales inválidas.")
        if not user.is_active:
            raise serializers.ValidationError("Usuario inactivo.")
        if not user.is_verified:
            raise EmailNotVerifiedError
        refresh = RefreshToken.for_user(user)
        refresh['role'] = user.role
        access_token = refresh.access_token
        # Como TokenObtainPairSerializer, al que reemplaza: sin esto `last_login` nunca se llenaba (el panel no mostraba
        # el último acceso y el piloto no podía confirmar que el participante inició sesión)
        if jwt_settings.api_settings.UPDATE_LAST_LOGIN:
            update_last_login(None, user)
        return {"user": user, "refresh": str(refresh), "access": str(access_token)}


class LogoutSerializer(serializers.Serializer):
    refresh = serializers.CharField()


class PasswordResetRequestSerializer(serializers.Serializer):
    email = serializers.EmailField()


class PasswordResetConfirmSerializer(serializers.Serializer):
    token = serializers.CharField()
    # La vista valida la clave con el usuario (similitud con sus datos): aquí no se repite
    new_password = serializers.CharField(write_only=True)


SOLO_QUIEN_PUBLICA_ENLACES = "Solo el gestor cultural y el artista publican enlaces: deja este campo vacío."
SOLO_QUIEN_PUBLICA_CONTACTO = "Solo el gestor cultural y el artista muestran su contacto en público."


APELLIDO_REQUERIDO = "Escribe tu apellido para guardar los cambios"


class UserMeSerializer(serializers.ModelSerializer):
    avatar_url = serializers.SerializerMethodField(read_only=True)
    # Subastas ganadas sin pagar (#508): la sala deshabilita el botón de pujar con el mensaje de la API
    bids_blocked = serializers.BooleanField(read_only=True)
    # V-0037 (G): si debe aceptar las versiones vigentes de los Términos y la privacidad antes de comprar o vender
    legal_pending = serializers.SerializerMethodField()
    avatar = serializers.FileField(write_only=True, required=False, allow_null=True, validators=[IMAGE_UPLOAD])

    class Meta:
        model = User
        fields = (
            "id", "email", "first_name", "last_name", "role", "phone", "avatar_url", "avatar", "is_verified",
            # Contacto y redes de la cuenta (#512): opcionales, solo se publican con show_public_contact
            "website_url", "instagram_url", "facebook_url", "tiktok_url", "youtube_url", "show_public_contact",
            "bids_blocked", "privacy_policy_version", "terms_version", "legal_pending",
        )
        read_only_fields = ("id", "email", "role", "is_verified", "bids_blocked", "privacy_policy_version",
                            "terms_version")

    def validate_phone(self, value):
        return validate_optional_phone(value)

    def validate_last_name(self, value):
        # V-0035: todos los roles tienen apellido, como en el registro; una cuenta vieja sin él lo escribe al guardar
        value = value.strip()
        if not value:
            raise serializers.ValidationError(APELLIDO_REQUERIDO)
        return value

    def validate(self, attrs):
        # #518: el comprador y el administrador no publican enlaces; se rechazan con su campo (lo vacío no cambia nada)
        user = self.instance
        if user is not None and not user.publishes_contact:
            errores = {campo: SOLO_QUIEN_PUBLICA_ENLACES for campo in User.ACCOUNT_LINKS if attrs.get(campo)}
            if attrs.get("show_public_contact"):
                errores["show_public_contact"] = SOLO_QUIEN_PUBLICA_CONTACTO
            if errores:
                raise serializers.ValidationError(errores)
        return attrs

    def get_legal_pending(self, obj):
        return aceptacion_legal.pendiente(obj)

    def get_avatar_url(self, obj):
        if not obj.avatar:
            return ""
        request = self.context.get("request")
        return request.build_absolute_uri(obj.avatar.url) if request else obj.avatar.url


class PublicUserSummarySerializer(UserMeSerializer):
    """Datos mínimos de un usuario para listas públicas (p. ej. seguidores). No expone email ni teléfono."""

    class Meta(UserMeSerializer.Meta):
        fields = ("id", "first_name", "last_name", "avatar_url")
        read_only_fields = fields


ACEPTAR_PRIVACIDAD = "Marca la casilla de la Política de privacidad para continuar."
ACEPTAR_TERMINOS = "Marca la casilla de los Términos y condiciones para continuar."


class LegalAcceptanceSerializer(serializers.Serializer):
    """V-0037 (G): «Actualizamos los términos y la política». Las dos casillas, aparte y marcadas."""

    accept_privacy_policy = serializers.BooleanField(
        error_messages={"required": ACEPTAR_PRIVACIDAD, "null": ACEPTAR_PRIVACIDAD})
    accept_terms = serializers.BooleanField(error_messages={"required": ACEPTAR_TERMINOS, "null": ACEPTAR_TERMINOS})

    def validate_accept_privacy_policy(self, value):
        if value is not True:
            raise serializers.ValidationError(ACEPTAR_PRIVACIDAD)
        return value

    def validate_accept_terms(self, value):
        if value is not True:
            raise serializers.ValidationError(ACEPTAR_TERMINOS)
        return value


class PasswordChangeSerializer(serializers.Serializer):
    current_password = serializers.CharField(write_only=True)
    new_password = serializers.CharField(write_only=True)

    def validate_new_password(self, value):
        # Con el usuario, para rechazar claves parecidas a su correo o nombre
        validate_password(value, user=self.context.get("user"))
        return value

