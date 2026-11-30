"""
Custom JWT serializers y tokens para incluir claims personalizados como role.
"""
from django.db import transaction
from rest_framework_simplejwt.exceptions import TokenError
from rest_framework_simplejwt.serializers import TokenObtainPairSerializer, TokenRefreshSerializer
from rest_framework_simplejwt.settings import api_settings
from rest_framework_simplejwt.token_blacklist.models import OutstandingToken
from rest_framework_simplejwt.tokens import RefreshToken
from rest_framework_simplejwt.utils import datetime_from_epoch, get_md5_hash_password

from apps.users.models import User


class CustomTokenObtainPairSerializer(TokenObtainPairSerializer):
    """
    Serializer personalizado que agrega el claim 'role' al JWT.
    """

    @classmethod
    def get_token(cls, user):
        token = super().get_token(user)
        token["role"] = user.role
        return token


class CustomRefreshToken(RefreshToken):
    """Refresh token con claim 'role' incluido."""

    @classmethod
    def for_user(cls, user):
        token = super().for_user(user)
        token['role'] = user.role
        return token


class ActiveUserTokenRefreshSerializer(TokenRefreshSerializer):
    """
    Renovación con rotación real: devuelve access + refresh nuevo y deja el refresh usado
    en la lista negra. Rechaza la renovación si el usuario fue suspendido o eliminado, y si
    dos peticiones usan a la vez el mismo refresh solo la primera lo consigue rotar.
    """

    def validate(self, attrs):
        refresh = self.token_class(attrs["refresh"])  # TokenError: inválido, expirado o en lista negra
        user_id = refresh.get(api_settings.USER_ID_CLAIM)
        # Con la fila del usuario bloqueada: un cambio de clave simultáneo (revoke_all_sessions) y esta rotación
        # se ordenan, y el refresh nuevo no se cuela sin revocar. Con CHECK_REVOKE_TOKEN el refresh y el access
        # llevan el hash de la clave con la que se emitieron: si la clave cambió, ambos dejan de valer.
        with transaction.atomic():
            user = User.objects.select_for_update().filter(pk=user_id, is_active=True).first()
            if user is None:
                raise TokenError("Usuario inactivo.")
            if refresh.get(api_settings.REVOKE_TOKEN_CLAIM) != get_md5_hash_password(user.password):
                raise TokenError("La contraseña cambió: inicia sesión de nuevo.")
            return self._rotate(refresh, user_id)

    def _rotate(self, refresh, user_id):
        # Solo rotan los refresh que figuran como vigentes de ese usuario: los emitidos por una rotación anterior
        # a que se registraran (o ya revocados por un cambio de clave) no se cuelan.
        if not OutstandingToken.objects.filter(jti=refresh[api_settings.JTI_CLAIM], user_id=user_id).exists():
            raise TokenError("Refresh desconocido.")

        # simplejwt 5.3.1 ignora si el token ya estaba en la lista negra al rotarlo: entre
        # check_blacklist() y blacklist() otra petición con el mismo refresh podría colarse.
        # get_or_create sobre la restricción única deja created=False a la que llega segunda.
        _, created = refresh.blacklist()
        if not created:
            raise TokenError("Refresh ya usado.")

        data = {"access": str(refresh.access_token)}
        refresh.set_jti()
        refresh.set_exp()
        refresh.set_iat()
        data["refresh"] = str(refresh)
        # simplejwt 5.3.1 no registra el refresh rotado como vigente: sin esta fila no se podría cerrar
        # esa sesión al cambiar la clave (solo se revocan los tokens que figuran a nombre del usuario).
        # Si se migra a super().validate() de una versión que ya lo registra, esta fila se duplicaría (jti único).
        OutstandingToken.objects.create(
            user_id=user_id,
            jti=refresh[api_settings.JTI_CLAIM],
            token=data["refresh"],
            created_at=refresh.current_time,
            expires_at=datetime_from_epoch(refresh["exp"]),
        )
        return data
