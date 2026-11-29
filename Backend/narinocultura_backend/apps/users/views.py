import logging

from django.contrib.auth.password_validation import validate_password
from django.core.exceptions import ValidationError as DjangoValidationError
from django.db import transaction
from django.http import HttpResponse
from django.utils import timezone
from rest_framework import generics, status
from rest_framework.exceptions import ValidationError
from rest_framework.permissions import AllowAny, IsAuthenticated
from rest_framework.response import Response
from rest_framework.views import APIView
from rest_framework_simplejwt.exceptions import TokenError
from rest_framework_simplejwt.token_blacklist.models import BlacklistedToken, OutstandingToken
from rest_framework_simplejwt.tokens import RefreshToken

from apps.users.models import EmailVerification, PasswordReset, User
from apps.users.serializers import (
    EmailVerificationSerializer,
    LoginSerializer,
    LogoutSerializer,
    PasswordChangeSerializer,
    PasswordResetConfirmSerializer,
    PasswordResetRequestSerializer,
    RegisterSerializer,
    ResendVerificationSerializer,
    UserMeSerializer,
)
from apps.users.token_serializers import ActiveUserTokenRefreshSerializer, CustomTokenObtainPairSerializer
from services.email_service import EmailService
from services.notification_service import NotificationService
from utils.exceptions import PaymentInProgressError
from utils.throttling import AuthAnonThrottle, PasswordResetThrottle, ResendVerificationThrottle

logger = logging.getLogger(__name__)


class RegisterAPIView(APIView):
    permission_classes = [AllowAny]
    throttle_classes = [AuthAnonThrottle]

    @transaction.atomic
    def post(self, request):
        serializer = RegisterSerializer(data=request.data)
        serializer.is_valid(raise_exception=True)
        user = serializer.save(is_active=True, is_verified=False)
        verification = EmailVerification.issue_for_user(user)
        email_result = EmailService.send_verification_email(
            user.email,
            verification.token,
            user.first_name,
        )
        if not email_result.ok:
            logger.error(f"Error al enviar email de verificacion a {user.email}: {email_result.error_message}")
            return Response(
                {"detail": f"Registro creado pero hubo un error al enviar el correo: {email_result.error_message}"},
                status=status.HTTP_201_CREATED,
            )
        return Response(
            {"detail": "Registro exitoso. Revisa tu correo para verificar la cuenta."},
            status=status.HTTP_201_CREATED,
        )


class VerifyEmailAPIView(APIView):
    permission_classes = [AllowAny]

    @transaction.atomic
    def _verify_token(self, token):
        verification = (
            EmailVerification.objects.select_related("user")
            .filter(token=token, used=False)
            .first()
        )
        if not verification or not verification.is_valid():
            return False, "Token invalido o expirado."

        verification.used = True
        verification.save(update_fields=["used", "updated_at"])
        user = verification.user
        user.is_verified = True
        user.save(update_fields=["is_verified", "updated_at"])
        return True, "Email verificado correctamente."

    def get(self, request):
        token = request.query_params.get("token", "").strip()
        if not token:
            return HttpResponse(
                "<h1>Enlace invalido</h1><p>Falta el token de verificacion.</p>",
                status=400,
            )

        ok, message = self._verify_token(token)
        if not ok:
            return HttpResponse(
                f"<h1>No se pudo verificar</h1><p>{message}</p>",
                status=400,
            )

        return HttpResponse(
            "<h1>Correo verificado</h1><p>Tu cuenta fue activada correctamente. Ya puedes iniciar sesion.</p>",
            status=200,
        )

    def post(self, request):
        serializer = EmailVerificationSerializer(data=request.data)
        serializer.is_valid(raise_exception=True)
        ok, message = self._verify_token(serializer.validated_data["token"])
        if not ok:
            return Response({"detail": message}, status=400)
        return Response({"detail": message})


class ResendVerificationAPIView(APIView):
    """POST /auth/resend-verification/ {"email"}: envía un nuevo enlace de verificación.

    Responde siempre lo mismo, exista o no la cuenta, para no revelar qué correos están
    registrados. Cada enlace nuevo invalida los anteriores."""

    permission_classes = [AllowAny]
    throttle_classes = [ResendVerificationThrottle]

    GENERIC_DETAIL = "Si la cuenta existe y no está verificada, enviamos un nuevo enlace a tu correo."

    @transaction.atomic
    def post(self, request):
        serializer = ResendVerificationSerializer(data=request.data)
        serializer.is_valid(raise_exception=True)
        user = User.objects.filter(
            email__iexact=serializer.validated_data["email"], is_active=True, is_verified=False
        ).first()
        if user:
            EmailVerification.objects.filter(user=user, used=False).update(used=True)
            verification = EmailVerification.issue_for_user(user)
            result = EmailService.send_verification_email(user.email, verification.token, user.first_name)
            if not result.ok:
                logger.error("Error al reenviar verificación a %s: %s", user.email, result.error_message)
        return Response({"detail": self.GENERIC_DETAIL})


class LoginAPIView(APIView):
    permission_classes = [AllowAny]
    throttle_classes = [AuthAnonThrottle]

    def post(self, request):
        serializer = LoginSerializer(data=request.data, context={"request": request})
        serializer.is_valid(raise_exception=True)
        return Response(
            {
                "access": serializer.validated_data["access"],
                "refresh": serializer.validated_data["refresh"],
            }
        )


class TokenRefreshAPIView(APIView):
    permission_classes = [AllowAny]

    def post(self, request):
        refresh = request.data.get("refresh")
        if not refresh:
            return Response({"detail": "El campo refresh es obligatorio."}, status=400)
        serializer = ActiveUserTokenRefreshSerializer(data={"refresh": refresh})
        try:
            serializer.is_valid(raise_exception=True)
        except (TokenError, ValidationError):
            # Contrato histórico de los clientes (web y app): 400 con este mensaje
            # para token inválido, expirado, en lista negra o de usuario inactivo.
            return Response({"detail": "Refresh token invalido."}, status=400)
        return Response({"access": serializer.validated_data["access"], "refresh": serializer.validated_data["refresh"]})


class LogoutAPIView(APIView):
    def post(self, request):
        serializer = LogoutSerializer(data=request.data)
        serializer.is_valid(raise_exception=True)
        refresh = serializer.validated_data["refresh"]
        try:
            token = RefreshToken(refresh)
            token.blacklist()
        except Exception:
            return Response(
                {"detail": "No fue posible cerrar sesion con este token."},
                status=400,
            )
        return Response({"detail": "Sesion cerrada correctamente."})


class PasswordResetRequestAPIView(APIView):
    permission_classes = [AllowAny]
    throttle_classes = [PasswordResetThrottle]

    @transaction.atomic
    def post(self, request):
        serializer = PasswordResetRequestSerializer(data=request.data)
        serializer.is_valid(raise_exception=True)
        email = serializer.validated_data["email"]
        user = User.objects.filter(email=email).first()
        if user:
            reset = PasswordReset.issue_for_user(user)
            EmailService.send_password_reset_email(user.email, reset.token, user.first_name)
        return Response(
            {
                "detail": (
                    "Si el email existe, se enviaron instrucciones de recuperacion."
                )
            }
        )


def revoke_all_sessions(user) -> None:
    """Pone en la lista negra todos los refresh vigentes de la persona: quien tuviera la clave vieja pierde la sesión.

    Bloquea la fila del usuario para ordenarse con una rotación simultánea de refresh. Los access ya emitidos
    siguen valiendo hasta ACCESS_TOKEN_LIFETIME (30 min por defecto)."""
    with transaction.atomic():
        User.objects.select_for_update().get(pk=user.pk)
        BlacklistedToken.objects.bulk_create(
            [
                BlacklistedToken(token=token)
                for token in OutstandingToken.objects.filter(
                    user=user, blacklistedtoken=None, expires_at__gt=timezone.now()
                )
            ],
            ignore_conflicts=True,
        )


class PasswordResetConfirmAPIView(APIView):
    permission_classes = [AllowAny]

    @transaction.atomic
    def post(self, request):
        serializer = PasswordResetConfirmSerializer(data=request.data)
        serializer.is_valid(raise_exception=True)
        token = serializer.validated_data["token"]
        new_password = serializer.validated_data["new_password"]
        reset = (
            PasswordReset.objects.select_related("user")
            .select_for_update(of=("self",))
            .filter(token=token, used=False)
            .first()
        )
        if not reset or not reset.is_valid():
            return Response({"detail": "Token invalido o expirado."}, status=400)
        user = reset.user
        try:
            validate_password(new_password, user=user)
        except DjangoValidationError as exc:
            raise ValidationError({"new_password": list(exc.messages)}) from exc
        reset.used = True
        reset.save(update_fields=["used", "updated_at"])
        user.set_password(new_password)
        user.save(update_fields=["password", "updated_at"])
        revoke_all_sessions(user)
        return Response({"detail": "Contrasena actualizada correctamente."})


class MeAPIView(generics.RetrieveUpdateAPIView):
    serializer_class = UserMeSerializer

    def get_object(self):
        return self.request.user


class MePasswordAPIView(APIView):
    @transaction.atomic
    def patch(self, request):
        serializer = PasswordChangeSerializer(data=request.data, context={"user": request.user})
        serializer.is_valid(raise_exception=True)
        current_password = serializer.validated_data["current_password"]
        new_password = serializer.validated_data["new_password"]
        if not request.user.check_password(current_password):
            return Response(
                {"detail": "La contrasena actual no es correcta."},
                status=400,
            )
        request.user.set_password(new_password)
        request.user.save(update_fields=["password", "updated_at"])
        revoke_all_sessions(request.user)
        # Este dispositivo sigue con sesión: recibe tokens nuevos (el refresh queda registrado como vigente)
        refresh = CustomTokenObtainPairSerializer.get_token(request.user)
        return Response(
            {
                "detail": "Contrasena actualizada correctamente.",
                "access": str(refresh.access_token),
                "refresh": str(refresh),
            }
        )

    # El frontend envía POST; se aceptan ambos métodos.
    post = patch


class DeleteAccountAPIView(APIView):
    """
    Endpoint para eliminar la cuenta del usuario autenticado.
    Requiere autenticación JWT y validación de contraseña.
    """

    permission_classes = [IsAuthenticated]

    def delete(self, request):
        """
        Elimina la cuenta del usuario actual. Las órdenes se conservan como soporte del pago: Order.buyer,
        OrderItem.seller y OrderItem.artwork quedan en NULL y la orden guarda la copia del comprador y de la obra.

        Request body:
        {
            "password": "tu_contraseña_actual"
        }
        """
        password = request.data.get("password", "").strip()

        if not password:
            return Response(
                {"detail": "La contraseña es requerida para eliminar la cuenta."},
                status=status.HTTP_400_BAD_REQUEST,
            )

        if not request.user.check_password(password):
            return Response(
                {"detail": "La contraseña no es correcta."},
                status=status.HTTP_400_BAD_REQUEST,
            )

        user_email = request.user.email
        user_id = request.user.id

        try:
            with transaction.atomic():
                # El registro de notificaciones se conserva, pero sin el correo ni el nombre de esta persona
                NotificationService.scrub_person(user_email)
                # Eliminar el usuario (CASCADE se encarga de los datos relacionados)
                request.user.delete()

            logger.info(f"Usuario {user_email} (ID: {user_id}) eliminó su cuenta exitosamente.")

            return Response(
                {
                    "detail": "Tu cuenta ha sido eliminada permanentemente.",
                    "message": (
                        "Los datos de tu perfil fueron eliminados. Las órdenes de compra se conservan, con tu "
                        "nombre y correo cuando eres el comprador, como soporte de los pagos."
                    ),
                },
                status=status.HTTP_204_NO_CONTENT,
            )
        except PaymentInProgressError as exc:
            # Una obra tiene un pago en curso: la cuenta no se toca (la transacción se revirtió); reintentar luego
            logger.info(f"Usuario {user_email} (ID: {user_id}) no puede eliminar su cuenta aún: hay un pago en curso.")
            return Response(
                {"detail": str(exc.detail), "code": exc.default_code},
                status=status.HTTP_409_CONFLICT,
            )
        except Exception as e:
            logger.error(f"Error al eliminar cuenta del usuario {user_email}: {str(e)}")
            return Response(
                {"detail": "Ocurrió un error al eliminar tu cuenta. Intenta más tarde."},
                status=status.HTTP_500_INTERNAL_SERVER_ERROR,
            )
