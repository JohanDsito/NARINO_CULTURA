import logging

from django.conf import settings
from django.core.exceptions import ValidationError as DjangoValidationError
from django.db import transaction
from django.shortcuts import render
from rest_framework import generics, status
from rest_framework.exceptions import ValidationError
from rest_framework.permissions import AllowAny, IsAuthenticated
from rest_framework.response import Response
from rest_framework.views import APIView
from rest_framework_simplejwt.exceptions import TokenError
from rest_framework_simplejwt.tokens import RefreshToken

from apps.users.models import EmailVerification, PasswordReset, User
from apps.users.password_reset import INVALID_RESET_TOKEN_MESSAGE, InvalidResetTokenError, confirm_password_reset
from apps.users.public_contact import ORGANIZER_FIELDS
from apps.users.serializers import (
    EmailVerificationSerializer,
    LegalAcceptanceSerializer,
    LoginSerializer,
    LogoutSerializer,
    PasswordChangeSerializer,
    PasswordResetConfirmSerializer,
    PasswordResetRequestSerializer,
    RegisterSerializer,
    ResendVerificationSerializer,
    UserMeSerializer,
)
from apps.users.sessions import revoke_all_sessions
from apps.users.tasks import send_verification_email
from apps.users.token_serializers import ActiveUserTokenRefreshSerializer, CustomTokenObtainPairSerializer
from services import aceptacion_legal
from services.email_service import EmailService
from services.notification_service import NotificationService
from services.payout_service import PayoutService
from services.pendientes_de_la_cuenta import pendientes
from utils.exceptions import AuctionInProgressError, PaymentInProgressError
from utils.list_cache import invalidate_list_cache
from utils.public_urls import public_web_url
from utils.throttling import (
    AuthAnonThrottle,
    PasswordResetConfirmThrottle,
    PasswordResetThrottle,
    ResendVerificationThrottle,
)

logger = logging.getLogger(__name__)

VERIFIED_MESSAGE = "Tu correo quedó verificado. Ya puedes iniciar sesión."
ALREADY_VERIFIED_MESSAGE = "Tu correo ya estaba verificado. Ya puedes iniciar sesión."


def enviar_verificacion(verification):
    """Encola el correo con el enlace después de guardar la cuenta: quien se registra no espera al proveedor de correo
    ni ve sus errores, y la tarea reintenta si falla. Si no se puede encolar, queda en el registro y la persona puede
    pedir el enlace otra vez desde el inicio de sesión."""

    def encolar():
        try:
            send_verification_email.delay(str(verification.id))
        except Exception:
            logger.exception("No se pudo encolar el correo de verificación de la cuenta %s", verification.user_id)

    transaction.on_commit(encolar)


class RegisterAPIView(APIView):
    permission_classes = [AllowAny]
    throttle_classes = [AuthAnonThrottle]

    @transaction.atomic
    def post(self, request):
        serializer = RegisterSerializer(data=request.data)
        serializer.is_valid(raise_exception=True)
        user = serializer.save(is_active=True, is_verified=False)
        enviar_verificacion(EmailVerification.issue_for_user(user))
        return Response(
            {"detail": "Registro exitoso. Revisa tu correo para verificar la cuenta."},
            status=status.HTTP_201_CREATED,
        )


class VerifyEmailAPIView(APIView):
    permission_classes = [AllowAny]

    @transaction.atomic
    def _verify_token(self, token):
        verification = EmailVerification.objects.select_related("user").filter(token=token).first()
        # Abrir el enlace otra vez (o que el filtro del correo lo abra antes) no es un error si la cuenta ya quedó
        # verificada: se dice así en vez de «el enlace no es válido»
        if verification and verification.used and verification.user.is_verified:
            return True, ALREADY_VERIFIED_MESSAGE
        if not verification or not verification.is_valid():
            return False, INVALID_RESET_TOKEN_MESSAGE

        verification.used = True
        verification.save(update_fields=["used", "updated_at"])
        user = verification.user
        user.is_verified = True
        user.save(update_fields=["is_verified", "updated_at"])
        return True, VERIFIED_MESSAGE

    def get(self, request):
        token = request.query_params.get("token", "").strip()
        if not token:
            return self._page(
                request, False, "Enlace inválido",
                "Al enlace de verificación le falta su código. Ábrelo de nuevo desde el correo.",
            )
        ok, message = self._verify_token(token)
        if not ok:
            return self._page(request, False, "No se pudo verificar", message)
        return self._page(request, True, "Correo verificado", message)

    @staticmethod
    def _page(request, ok, heading, message):
        """La página que abre el enlace directo del correo, con la marca de la web (no JSON ni HTML suelto)."""
        context = {"heading": heading, "message": message, "web_url": public_web_url()}
        return render(request._request, "pages/verify_email.html", context, status=200 if ok else 400)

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
            enviar_verificacion(EmailVerification.issue_for_user(user))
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
            return Response({"detail": "La sesión no es válida o ya venció. Inicia sesión de nuevo."}, status=400)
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
                {"detail": "No fue posible cerrar la sesión."},
                status=400,
            )
        return Response({"detail": "Sesión cerrada correctamente."})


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


class PasswordResetConfirmAPIView(APIView):
    permission_classes = [AllowAny]
    # Sin límite se podrían probar tokens a ritmo de máquina; cupo propio, aparte del de login y registro
    throttle_classes = [PasswordResetConfirmThrottle]

    def post(self, request):
        serializer = PasswordResetConfirmSerializer(data=request.data)
        serializer.is_valid(raise_exception=True)
        try:
            confirm_password_reset(serializer.validated_data["token"], serializer.validated_data["new_password"])
        except InvalidResetTokenError as exc:
            return Response({"detail": str(exc)}, status=400)
        except DjangoValidationError as exc:
            raise ValidationError({"new_password": list(exc.messages)}) from exc
        return Response({"detail": "Contraseña actualizada correctamente."})


def _nombre_completo(user):
    return f"{user.first_name} {user.last_name}".strip()


def _seguir_el_nombre(user, nombre_antes, completo_antes):
    """Si el nombre artístico era el nombre de la cuenta, cambia con él (5-dic): en la web, cambiar el nombre en «Mi
    perfil» no cambiaba el de las obras ni el del perfil del creador. Un nombre artístico propio no se toca."""
    from apps.artists.models import ArtistProfile

    perfil = ArtistProfile.objects.filter(user=user).first()
    if perfil is None:
        return
    nuevo = {completo_antes: _nombre_completo(user), nombre_antes: user.first_name}.get(perfil.artistic_name)
    if nuevo and nuevo != perfil.artistic_name:
        perfil.artistic_name = nuevo
        perfil.save(update_fields=["artistic_name", "updated_at"])


class MeAPIView(generics.RetrieveUpdateAPIView):
    serializer_class = UserMeSerializer

    def get_object(self):
        return self.request.user

    def perform_update(self, serializer):
        user = serializer.instance
        antes = (user.first_name, _nombre_completo(user))
        serializer.save()
        _seguir_el_nombre(user, *antes)
        # La agenda pública y el directorio de artistas muestran el nombre o el contacto de la cuenta (#512, V-0035)
        if ORGANIZER_FIELDS & serializer.validated_data.keys():
            invalidate_list_cache("events")
            invalidate_list_cache("artists")


class MeLegalAPIView(APIView):
    """POST /users/me/legal/ (V-0037, G): acepta las versiones vigentes de la Política de privacidad y de los Términos
    y condiciones. Responde la cuenta, ya sin `legal_pending`."""

    def post(self, request):
        LegalAcceptanceSerializer(data=request.data).is_valid(raise_exception=True)
        aceptacion_legal.aceptar(request.user)
        return Response(UserMeSerializer(request.user, context={"request": request}).data)


class LegalInfoAPIView(APIView):
    """GET /legal/ (V-0037, G), público: las versiones vigentes y la comisión de hoy, para la página de los Términos."""

    permission_classes = [AllowAny]
    authentication_classes = []

    def get(self, request):
        return Response({
            "terms_version": settings.TERMS_VERSION,
            "privacy_policy_version": settings.PRIVACY_POLICY_VERSION,
            "commission_percent": f"{PayoutService.porcentaje_de_comision().normalize():f}",
        })


class MePasswordAPIView(APIView):
    @transaction.atomic
    def patch(self, request):
        serializer = PasswordChangeSerializer(data=request.data, context={"user": request.user})
        serializer.is_valid(raise_exception=True)
        current_password = serializer.validated_data["current_password"]
        new_password = serializer.validated_data["new_password"]
        if not request.user.check_password(current_password):
            return Response(
                {"detail": "La contraseña actual no es correcta."},
                status=400,
            )
        request.user.set_password(new_password)
        request.user.save(update_fields=["password", "updated_at"])
        revoke_all_sessions(request.user)
        # Este dispositivo sigue con sesión: recibe tokens nuevos (el refresh queda registrado como vigente)
        refresh = CustomTokenObtainPairSerializer.get_token(request.user)
        return Response(
            {
                "detail": "Contraseña actualizada correctamente.",
                "access": str(refresh.access_token),
                "refresh": str(refresh),
            }
        )

    # El frontend envía POST; se aceptan ambos métodos.
    post = patch


UNICO_ADMINISTRADOR = "Eres el único administrador: crea otro antes de eliminar tu cuenta."
PENDIENTES_AL_ELIMINAR = "Antes de eliminar tu cuenta, cierra lo que tienes pendiente."


class DeleteAccountAPIView(APIView):
    """
    Endpoint para eliminar la cuenta del usuario autenticado.
    Requiere autenticación JWT y validación de contraseña.
    """

    permission_classes = [IsAuthenticated]

    @staticmethod
    def _es_el_unico_administrador(user) -> bool:
        """V-0035: la plataforma no se queda sin quien modere. Bloquea a los administradores activos (en orden de pk,
        como el panel) para que dos que se eliminan a la vez no se salten la regla."""
        if user.role != User.Role.ADMINISTRADOR:
            return False
        activos = list(
            User.objects.select_for_update()
            .filter(role=User.Role.ADMINISTRADOR, is_active=True)
            .order_by("pk")
            .values_list("pk", flat=True)
        )
        return activos == [user.pk]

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
                if self._es_el_unico_administrador(request.user):
                    return Response({"detail": UNICO_ADMINISTRADOR, "code": "last_admin"}, status=status.HTTP_409_CONFLICT)
                # V-0037 (H): ventas o compras sin entregar, reclamos y subastas vivas se cierran antes; no se borra nada
                faltan = pendientes(request.user)
                if faltan:
                    return Response(
                        {"detail": PENDIENTES_AL_ELIMINAR, "code": "pending_items", "pending": faltan},
                        status=status.HTTP_409_CONFLICT,
                    )
                # El registro de notificaciones se conserva, pero sin el correo ni el nombre de esta persona
                NotificationService.scrub_person(user_email)
                # Eliminar el usuario (CASCADE se encarga de los datos relacionados)
                request.user.delete()

            logger.info(f"Usuario {user_email} (ID: {user_id}) eliminó su cuenta exitosamente.")

            return Response(status=status.HTTP_204_NO_CONTENT)
        except (PaymentInProgressError, AuctionInProgressError) as exc:
            # Una obra tiene un pago en curso o una subasta viva: la cuenta no se toca (la transacción se revirtió)
            logger.info(
                f"Usuario {user_email} (ID: {user_id}) no puede eliminar su cuenta aún: "
                "hay un pago en curso o una subasta viva."
            )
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
