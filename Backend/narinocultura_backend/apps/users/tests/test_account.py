"""Ciclo de vida de la cuenta: registro, verificación, tokens, perfil propio, contraseña y baja."""
import io
from datetime import timedelta
from decimal import Decimal
from unittest.mock import patch

from celery.exceptions import Retry
from django.core import mail
from django.core.files.uploadedfile import SimpleUploadedFile
from django.utils import timezone
from PIL import Image
from rest_framework.test import APITestCase
from rest_framework_simplejwt.token_blacklist.models import OutstandingToken
from rest_framework_simplejwt.tokens import AccessToken, RefreshToken

from apps.marketplace.models import Order, OrderItem
from apps.users.models import EmailVerification, PasswordReset, User
from apps.users.tasks import send_verification_email
from services.email_service import EmailResult
from tests.factories import AdminUserFactory, ArtistProfileFactory, ArtworkFactory, UserFactory

PASSWORD = "Test1234!"


def png_upload(name="avatar.png"):
    buffer = io.BytesIO()
    Image.new("RGB", (2, 2), "red").save(buffer, format="PNG")
    return SimpleUploadedFile(name, buffer.getvalue(), content_type="image/png")


REGISTRO = {
    "email": "nuevo@test.com", "password": "StrongPass123!", "first_name": "Nuevo", "last_name": "Usuario",
    "role": "ARTISTA", "accept_privacy_policy": True,
}


class RegisterEmailFailureTests(APITestCase):
    @patch("apps.users.tasks.EmailService.send_verification_email")
    def test_account_is_created_and_the_answer_stays_plain_even_if_email_fails(self, mock_send):
        """El fallo del correo no llega a quien se registra: el registro responde lo de siempre y la tarea reintenta."""
        mock_send.return_value = EmailResult(ok=False, error_message="SMTP caído")
        with self.assertLogs("apps.users.tasks", level="WARNING"), self.captureOnCommitCallbacks(execute=True):
            r = self.client.post("/api/v1/auth/register/", REGISTRO, format="json")
        self.assertEqual(r.status_code, 201)
        self.assertEqual(r.data["detail"], "Registro exitoso. Revisa tu correo para verificar la cuenta.")
        self.assertNotIn("SMTP", r.data["detail"])
        user = User.objects.get(email="nuevo@test.com")
        self.assertFalse(user.is_verified)
        self.assertTrue(EmailVerification.objects.filter(user=user, used=False).exists())

    def test_nothing_is_sent_until_the_account_is_saved(self):
        with self.captureOnCommitCallbacks(execute=False) as callbacks:
            self.client.post("/api/v1/auth/register/", REGISTRO, format="json")
        self.assertEqual(mail.outbox, [])
        self.assertEqual(len(callbacks), 1)
        callbacks[0]()
        (email,) = mail.outbox
        self.assertEqual(email.to, ["nuevo@test.com"])

    @patch("apps.users.views.send_verification_email.delay", side_effect=ConnectionError("Redis caído"))
    def test_enqueue_failure_does_not_break_the_registration(self, _delay):
        with self.assertLogs("apps.users.views", level="ERROR"), self.captureOnCommitCallbacks(execute=True):
            r = self.client.post("/api/v1/auth/register/", REGISTRO, format="json")
        self.assertEqual(r.status_code, 201)
        self.assertTrue(User.objects.filter(email="nuevo@test.com").exists())


class VerificationEmailTaskTests(APITestCase):
    def setUp(self):
        self.user = UserFactory(is_verified=False, first_name="Ana")
        self.verification = EmailVerification.issue_for_user(self.user)

    @patch("apps.users.tasks.EmailService.send_verification_email", return_value=EmailResult(ok=False, error_message="Resend 429"))
    def test_failed_send_retries_with_backoff(self, _send):
        for attempt, countdown in ((0, 30), (1, 60), (2, 120)):
            with self.assertRaises(Retry) as ctx, self.assertLogs("apps.users.tasks", level="WARNING"):
                send_verification_email.apply(args=[str(self.verification.id)], retries=attempt, throw=True)
            self.assertEqual(ctx.exception.when, countdown)

    @patch("apps.users.tasks.EmailService.send_verification_email", return_value=EmailResult(ok=False, error_message="Resend 429"))
    def test_gives_up_after_the_last_retry(self, _send):
        with self.assertLogs("apps.users.tasks", level="ERROR") as logs:
            send_verification_email.apply(
                args=[str(self.verification.id)], retries=send_verification_email.max_retries, throw=True
            )
        self.assertIn("Resend 429", logs.output[0])

    def test_sends_the_link(self):
        send_verification_email.apply(args=[str(self.verification.id)], throw=True)
        (email,) = mail.outbox
        self.assertIn(self.verification.token, email.alternatives[0][0])

    def test_used_or_replaced_link_is_not_sent(self):
        self.verification.used = True
        self.verification.save(update_fields=["used"])
        send_verification_email.apply(args=[str(self.verification.id)], throw=True)
        self.assertEqual(mail.outbox, [])

    def test_verified_account_gets_no_email(self):
        self.user.is_verified = True
        self.user.save(update_fields=["is_verified"])
        send_verification_email.apply(args=[str(self.verification.id)], throw=True)
        self.assertEqual(mail.outbox, [])


class VerifyEmailLinkTests(APITestCase):
    URL = "/api/v1/auth/verify-email/"

    def setUp(self):
        self.user = UserFactory(is_verified=False)
        self.verification = EmailVerification.issue_for_user(self.user)

    def test_link_without_token_shows_error_page(self):
        r = self.client.get(f"{self.URL}?token=%20")
        self.assertEqual(r.status_code, 400)
        self.assertIn("Al enlace de verificación le falta su código", r.content.decode())

    def test_link_with_invalid_token_shows_error_page(self):
        r = self.client.get(f"{self.URL}?token=no-existe")
        self.assertEqual(r.status_code, 400)
        self.assertIn("El enlace o el código no es válido o ya venció. Pide uno nuevo.", r.content.decode())

    def test_opening_the_link_again_says_the_account_is_already_verified(self):
        """El segundo clic (o el filtro del correo que abrió el enlace antes) ya no muestra un error."""
        self.assertEqual(self.client.get(f"{self.URL}?token={self.verification.token}").status_code, 200)
        r = self.client.post(self.URL, {"token": self.verification.token}, format="json")
        self.assertEqual(r.status_code, 200)
        self.assertEqual(r.data["detail"], "Tu correo ya estaba verificado. Ya puedes iniciar sesión.")
        self.verification.refresh_from_db()
        self.assertTrue(self.verification.used)

    def test_used_link_of_an_unverified_account_still_fails(self):
        self.verification.used = True
        self.verification.save(update_fields=["used"])
        r = self.client.post(self.URL, {"token": self.verification.token}, format="json")
        self.assertEqual(r.status_code, 400)

    def test_post_without_token_returns_400(self):
        r = self.client.post(self.URL, {}, format="json")
        self.assertEqual(r.status_code, 400)
        self.assertIn("token", r.data)


class ResendVerificationFailureTests(APITestCase):
    @patch("apps.users.tasks.EmailService.send_verification_email")
    def test_email_failure_is_retried_and_response_stays_generic(self, mock_send):
        mock_send.return_value = EmailResult(ok=False, error_message="cuota agotada")
        UserFactory(email="pend@test.com", is_verified=False)
        with self.assertLogs("apps.users", level="WARNING") as logs, self.captureOnCommitCallbacks(execute=True):
            r = self.client.post("/api/v1/auth/resend-verification/", {"email": "pend@test.com"}, format="json")
        self.assertEqual(r.status_code, 200)
        self.assertIn("cuota agotada", "".join(logs.output))


class TokenRefreshTests(APITestCase):
    URL = "/api/v1/auth/token/refresh/"

    def test_valid_refresh_returns_new_access_and_rotated_refresh(self):
        refresh = RefreshToken.for_user(UserFactory())
        r = self.client.post(self.URL, {"refresh": str(refresh)}, format="json")
        self.assertEqual(r.status_code, 200)
        self.assertIn("access", r.data)
        self.assertTrue(r.data["refresh"])
        self.assertNotEqual(r.data["refresh"], str(refresh))

    def test_rotated_refresh_blacklists_old_and_new_one_works(self):
        old = str(RefreshToken.for_user(UserFactory()))
        first = self.client.post(self.URL, {"refresh": old}, format="json")
        self.assertEqual(first.status_code, 200)
        reuse = self.client.post(self.URL, {"refresh": old}, format="json")
        self.assertEqual(reuse.status_code, 400)
        self.assertEqual(reuse.data["detail"], "La sesión no es válida o ya venció. Inicia sesión de nuevo.")
        second = self.client.post(self.URL, {"refresh": first.data["refresh"]}, format="json")
        self.assertEqual(second.status_code, 200)
        self.assertNotEqual(second.data["refresh"], first.data["refresh"])

    def test_inactive_user_cannot_refresh(self):
        user = UserFactory()
        refresh = str(RefreshToken.for_user(user))
        User.objects.filter(pk=user.pk).update(is_active=False)
        r = self.client.post(self.URL, {"refresh": refresh}, format="json")
        self.assertEqual(r.status_code, 400)
        self.assertEqual(r.data["detail"], "La sesión no es válida o ya venció. Inicia sesión de nuevo.")

    def test_deleted_user_cannot_refresh(self):
        user = UserFactory()
        refresh = str(RefreshToken.for_user(user))
        User.objects.filter(pk=user.pk).delete()
        r = self.client.post(self.URL, {"refresh": refresh}, format="json")
        self.assertEqual(r.status_code, 400)
        self.assertEqual(r.data["detail"], "La sesión no es válida o ya venció. Inicia sesión de nuevo.")

    def test_rotation_keeps_role_claim_in_access_and_refresh(self):
        from apps.users.token_serializers import CustomRefreshToken

        user = UserFactory()
        r = self.client.post(self.URL, {"refresh": str(CustomRefreshToken.for_user(user))}, format="json")
        self.assertEqual(r.status_code, 200)
        self.assertEqual(AccessToken(r.data["access"])["role"], user.role)
        rotated = RefreshToken(r.data["refresh"])
        self.assertEqual(rotated["role"], user.role)
        self.assertEqual(rotated["user_id"], str(user.pk))

    def test_concurrent_reuse_only_first_rotates(self):
        """Simula la carrera: la 2.ª petición pasó check_blacklist antes de que la 1.ª
        escribiera en la lista negra; aun así no debe obtener un refresh nuevo."""
        old = str(RefreshToken.for_user(UserFactory()))
        with patch.object(RefreshToken, "check_blacklist", lambda self: None):
            first = self.client.post(self.URL, {"refresh": old}, format="json")
            second = self.client.post(self.URL, {"refresh": old}, format="json")
        self.assertEqual(first.status_code, 200)
        self.assertEqual(second.status_code, 400)
        self.assertEqual(second.data["detail"], "La sesión no es válida o ya venció. Inicia sesión de nuevo.")
        self.assertNotIn("refresh", second.data)

    def test_missing_refresh_returns_400(self):
        r = self.client.post(self.URL, {}, format="json")
        self.assertEqual(r.status_code, 400)
        self.assertEqual(r.data["detail"], "El campo refresh es obligatorio.")

    def test_invalid_refresh_returns_400(self):
        r = self.client.post(self.URL, {"refresh": "basura"}, format="json")
        self.assertEqual(r.status_code, 400)
        self.assertEqual(r.data["detail"], "La sesión no es válida o ya venció. Inicia sesión de nuevo.")


class RoleClaimTokenTests(APITestCase):
    def test_custom_serializer_and_refresh_token_include_role_claim(self):
        from apps.users.token_serializers import CustomRefreshToken, CustomTokenObtainPairSerializer

        user = UserFactory()
        self.assertEqual(CustomTokenObtainPairSerializer.get_token(user)["role"], user.role)
        self.assertEqual(CustomRefreshToken.for_user(user)["role"], user.role)


class LogoutTests(APITestCase):
    def setUp(self):
        self.user = UserFactory()
        self.client.force_authenticate(user=self.user)

    def test_blacklisted_refresh_cannot_be_reused(self):
        refresh = str(RefreshToken.for_user(self.user))
        self.assertEqual(self.client.post("/api/v1/auth/logout/", {"refresh": refresh}, format="json").status_code, 200)
        r = self.client.post("/api/v1/auth/token/refresh/", {"refresh": refresh}, format="json")
        self.assertEqual(r.status_code, 400)

    def test_invalid_refresh_returns_400(self):
        r = self.client.post("/api/v1/auth/logout/", {"refresh": "basura"}, format="json")
        self.assertEqual(r.status_code, 400)
        self.assertEqual(r.data["detail"], "No fue posible cerrar la sesión.")

    def test_logout_requires_authentication(self):
        self.client.force_authenticate(user=None)
        r = self.client.post("/api/v1/auth/logout/", {"refresh": "x"}, format="json")
        self.assertEqual(r.status_code, 401)


class PasswordResetConfirmTests(APITestCase):
    URL = "/api/v1/auth/password-reset/confirm/"

    def setUp(self):
        self.user = UserFactory()
        self.reset = PasswordReset.issue_for_user(self.user)

    def test_expired_token_is_rejected_and_password_kept(self):
        PasswordReset.objects.filter(id=self.reset.id).update(expires_at=timezone.now() - timedelta(minutes=1))
        r = self.client.post(self.URL, {"token": self.reset.token, "new_password": "NuevaClave123"}, format="json")
        self.assertEqual(r.status_code, 400)
        self.user.refresh_from_db()
        self.assertTrue(self.user.check_password(PASSWORD))

    def test_short_new_password_is_rejected(self):
        r = self.client.post(self.URL, {"token": self.reset.token, "new_password": "corta"}, format="json")
        self.assertEqual(r.status_code, 400)
        self.assertIn("new_password", r.data)

    def test_token_is_single_use(self):
        payload = {"token": self.reset.token, "new_password": "NuevaClave123"}
        self.assertEqual(self.client.post(self.URL, payload, format="json").status_code, 200)
        self.assertEqual(self.client.post(self.URL, payload, format="json").status_code, 400)


class NombreArtisticoTests(APITestCase):
    """Cambiar el nombre de la cuenta cambia el nombre artístico si era ese mismo (5-dic)."""

    URL = "/api/v1/users/me/"

    def perfil(self, nombre_artistico):
        perfil = ArtistProfileFactory(
            user=UserFactory(first_name="Ana", last_name="Pérez", role="ARTISTA"), artistic_name=nombre_artistico
        )
        self.client.force_authenticate(user=perfil.user)
        return perfil

    def test_el_nombre_completo_sigue_al_de_la_cuenta_y_se_ve_en_las_obras(self):
        perfil = self.perfil("Ana Pérez")
        obra = ArtworkFactory(artist=perfil)
        r = self.client.patch(self.URL, {"first_name": "Ana María"}, format="json")
        self.assertEqual(r.status_code, 200)
        perfil.refresh_from_db()
        self.assertEqual(perfil.artistic_name, "Ana María Pérez")
        detalle = self.client.get(f"/api/v1/artworks/{obra.id}/")
        self.assertEqual(detalle.data["artist_name"], "Ana María Pérez")

    def test_el_solo_nombre_sigue_al_nombre(self):
        perfil = self.perfil("Ana")
        self.client.patch(self.URL, {"first_name": "Anita", "last_name": "Gómez"}, format="json")
        perfil.refresh_from_db()
        self.assertEqual(perfil.artistic_name, "Anita")

    def test_un_nombre_artistico_propio_no_se_toca(self):
        perfil = self.perfil("Artesanías Jaramillo")
        self.client.patch(self.URL, {"first_name": "Anita"}, format="json")
        perfil.refresh_from_db()
        self.assertEqual(perfil.artistic_name, "Artesanías Jaramillo")

    def test_sin_cambio_de_nombre_no_se_guarda_el_perfil(self):
        perfil = self.perfil("Ana Pérez")
        antes = perfil.updated_at
        self.client.patch(self.URL, {"phone": ""}, format="json")
        perfil.refresh_from_db()
        self.assertEqual((perfil.artistic_name, perfil.updated_at), ("Ana Pérez", antes))


class MeTests(APITestCase):
    URL = "/api/v1/users/me/"

    def setUp(self):
        self.user = UserFactory(first_name="Ana", role="COMPRADOR")
        self.client.force_authenticate(user=self.user)

    def test_me_returns_own_data_without_avatar(self):
        r = self.client.get(self.URL)
        self.assertEqual(r.status_code, 200)
        self.assertEqual(r.data["email"], self.user.email)
        self.assertEqual(r.data["avatar_url"], "")
        self.assertNotIn("password", r.data)

    def test_update_profile_cannot_change_role_or_email(self):
        r = self.client.patch(
            self.URL, {"first_name": "Ana María", "role": "ADMINISTRADOR", "email": "x@test.com"}, format="json"
        )
        self.assertEqual(r.status_code, 200)
        self.user.refresh_from_db()
        self.assertEqual(self.user.first_name, "Ana María")
        self.assertEqual(self.user.role, "COMPRADOR")
        self.assertNotEqual(self.user.email, "x@test.com")

    def test_avatar_upload_returns_absolute_url(self):
        r = self.client.patch(self.URL, {"avatar": png_upload()}, format="multipart")
        self.assertEqual(r.status_code, 200)
        self.assertTrue(r.data["avatar_url"].startswith("http://testserver/"))
        self.assertIn("avatars/", r.data["avatar_url"])

    def test_non_image_avatar_is_rejected(self):
        fake = SimpleUploadedFile("avatar.png", b"no soy imagen", content_type="image/png")
        r = self.client.patch(self.URL, {"avatar": fake}, format="multipart")
        self.assertEqual(r.status_code, 400)
        self.assertIn("avatar", r.data)

    def test_me_requires_authentication(self):
        self.client.force_authenticate(user=None)
        self.assertEqual(self.client.get(self.URL).status_code, 401)


class ChangePasswordTests(APITestCase):
    URL = "/api/v1/users/me/password/"

    def setUp(self):
        self.user = UserFactory()
        self.client.force_authenticate(user=self.user)

    def test_wrong_current_password_is_rejected(self):
        r = self.client.patch(self.URL, {"current_password": "mala", "new_password": "NuevaClave123"}, format="json")
        self.assertEqual(r.status_code, 400)
        self.assertEqual(r.data["detail"], "La contraseña actual no es correcta.")
        self.user.refresh_from_db()
        self.assertTrue(self.user.check_password(PASSWORD))

    def test_change_via_post_updates_password(self):
        r = self.client.post(self.URL, {"current_password": PASSWORD, "new_password": "NuevaClave123"}, format="json")
        self.assertEqual(r.status_code, 200)
        self.user.refresh_from_db()
        self.assertTrue(self.user.check_password("NuevaClave123"))

    def test_short_new_password_is_rejected(self):
        r = self.client.patch(self.URL, {"current_password": PASSWORD, "new_password": "123"}, format="json")
        self.assertEqual(r.status_code, 400)
        self.assertIn("new_password", r.data)

    def test_requires_authentication(self):
        self.client.force_authenticate(user=None)
        r = self.client.patch(self.URL, {"current_password": PASSWORD, "new_password": "NuevaClave123"}, format="json")
        self.assertEqual(r.status_code, 401)


class DeleteAccountWithSalesTests(APITestCase):
    """Un artista con obras vendidas sí puede eliminar su cuenta: la orden se conserva con la copia de la obra."""

    URL = "/api/v1/auth/delete-account/"

    def setUp(self):
        self.artwork = ArtworkFactory(status="VENDIDA")
        self.artist = self.artwork.artist.user
        self.order = Order.objects.create(buyer=UserFactory(), total_amount=Decimal("150000.00"))
        self.item = OrderItem.objects.create(order=self.order, artwork=self.artwork, price=Decimal("150000.00"))
        self.client.force_authenticate(user=self.artist)

    def test_the_account_is_deleted_and_the_order_keeps_a_copy_without_the_seller(self):
        title, artist_name = self.artwork.title, self.artwork.artist.artistic_name
        with self.assertLogs("apps.users.views", level="INFO") as logs:
            r = self.client.delete(self.URL, {"password": PASSWORD}, format="json")
        self.assertEqual(r.status_code, 204)
        self.assertEqual([r.levelname for r in logs.records], ["INFO"])
        self.assertFalse(User.objects.filter(id=self.artist.id).exists())
        self.item.refresh_from_db()
        self.assertEqual((self.item.artwork, self.item.seller), (None, None))
        self.assertEqual((self.item.artwork_title, self.item.artist_name), (title, artist_name))
        self.assertTrue(Order.objects.filter(id=self.order.id).exists())

    def test_unexpected_error_still_returns_500_and_keeps_the_account(self):
        with (
            patch("apps.users.models.User.delete", side_effect=RuntimeError("base de datos caída")),
            self.assertLogs("apps.users.views", level="ERROR"),
        ):
            r = self.client.delete(self.URL, {"password": PASSWORD}, format="json")
        self.assertEqual(r.status_code, 500)
        self.assertTrue(User.objects.filter(id=self.artist.id).exists())



class SessionRevocationTests(APITestCase):
    """Cambiar o restablecer la clave cierra todas las sesiones: un refresh viejo deja de servir."""

    REFRESH_URL = "/api/v1/auth/token/refresh/"

    def setUp(self):
        self.user = UserFactory()
        self.other = UserFactory()
        # Dos dispositivos con sesión abierta, uno de ellos ya rotado, y la sesión de otra persona
        self.phone = str(RefreshToken.for_user(self.user))
        self.laptop = str(RefreshToken.for_user(self.user))
        self.rotated = self.client.post(self.REFRESH_URL, {"refresh": self.laptop}, format="json").data["refresh"]
        self.foreign = str(RefreshToken.for_user(self.other))

    def refresh_status(self, token):
        return self.client.post(self.REFRESH_URL, {"refresh": token}, format="json").status_code

    def test_changing_the_password_invalidates_every_refresh(self):
        self.client.force_authenticate(user=self.user)
        r = self.client.patch(
            "/api/v1/users/me/password/", {"current_password": PASSWORD, "new_password": "NuevaClave123"}, format="json"
        )
        self.assertEqual(r.status_code, 200)
        self.client.force_authenticate(user=None)
        self.assertEqual(self.refresh_status(self.phone), 400)
        self.assertEqual(self.refresh_status(self.rotated), 400)
        self.assertEqual(self.refresh_status(self.foreign), 200)

    def test_resetting_the_password_invalidates_every_refresh(self):
        reset = PasswordReset.issue_for_user(self.user)
        r = self.client.post(
            "/api/v1/auth/password-reset/confirm/", {"token": reset.token, "new_password": "NuevaClave123"}, format="json"
        )
        self.assertEqual(r.status_code, 200)
        self.assertEqual(self.refresh_status(self.phone), 400)
        self.assertEqual(self.refresh_status(self.rotated), 400)
        self.assertEqual(self.refresh_status(self.foreign), 200)

    def test_new_login_after_the_change_works(self):
        reset = PasswordReset.issue_for_user(self.user)
        self.client.post(
            "/api/v1/auth/password-reset/confirm/", {"token": reset.token, "new_password": "NuevaClave123"}, format="json"
        )
        r = self.client.post("/api/v1/auth/login/", {"email": self.user.email, "password": "NuevaClave123"}, format="json")
        self.assertEqual(r.status_code, 200)
        self.assertEqual(self.refresh_status(r.data["refresh"]), 200)


class AccessRevocationTests(APITestCase):
    """CHECK_REVOKE_TOKEN: los tokens llevan el hash de la clave; al cambiarla, access y refresh anteriores mueren."""

    ME_URL = "/api/v1/users/me/"
    REFRESH_URL = "/api/v1/auth/token/refresh/"
    CHANGE_URL = "/api/v1/users/me/password/"

    def setUp(self):
        self.user = UserFactory()
        self.old_access = str(RefreshToken.for_user(self.user).access_token)
        self.old_refresh = str(RefreshToken.for_user(self.user))

    def me_status(self, access):
        return self.client.get(self.ME_URL, HTTP_AUTHORIZATION=f"Bearer {access}").status_code

    def refresh_status(self, refresh):
        return self.client.post(self.REFRESH_URL, {"refresh": refresh}, format="json").status_code

    def change_password(self):
        self.client.force_authenticate(user=self.user)
        r = self.client.patch(
            self.CHANGE_URL, {"current_password": PASSWORD, "new_password": "NuevaClave123"}, format="json"
        )
        self.client.force_authenticate(user=None)
        return r

    def test_tokens_carry_the_password_hash_claim(self):
        self.assertEqual(self.me_status(self.old_access), 200)
        self.assertIn("hash_password", AccessToken(self.old_access))
        self.assertIn("hash_password", RefreshToken(self.old_refresh))

    def test_changing_the_password_kills_the_access_token_issued_before(self):
        self.assertEqual(self.change_password().status_code, 200)
        self.assertEqual(self.me_status(self.old_access), 401)
        self.assertEqual(self.refresh_status(self.old_refresh), 400)

    def test_the_tokens_returned_by_the_change_keep_this_device_signed_in(self):
        data = self.change_password().data
        self.assertEqual(self.me_status(data["access"]), 200)
        rotated = self.client.post(self.REFRESH_URL, {"refresh": data["refresh"]}, format="json")
        self.assertEqual(rotated.status_code, 200)
        # La rotación conserva el claim: el access y el refresh nuevos siguen valiendo
        self.assertEqual(self.me_status(rotated.data["access"]), 200)
        self.assertEqual(self.refresh_status(rotated.data["refresh"]), 200)

    def test_resetting_the_password_kills_the_access_token_issued_before(self):
        reset = PasswordReset.issue_for_user(self.user)
        r = self.client.post(
            "/api/v1/auth/password-reset/confirm/", {"token": reset.token, "new_password": "NuevaClave123"}, format="json"
        )
        self.assertEqual(r.status_code, 200)
        self.assertEqual(self.me_status(self.old_access), 401)
        self.assertEqual(self.refresh_status(self.old_refresh), 400)

    def test_login_and_rotation_issue_tokens_with_the_current_hash(self):
        r = self.client.post("/api/v1/auth/login/", {"email": self.user.email, "password": PASSWORD}, format="json")
        self.assertEqual(r.status_code, 200)
        self.assertEqual(self.me_status(r.data["access"]), 200)
        rotated = self.client.post(self.REFRESH_URL, {"refresh": r.data["refresh"]}, format="json")
        self.assertEqual(rotated.status_code, 200)
        self.assertEqual(self.me_status(rotated.data["access"]), 200)

    def test_another_user_is_not_affected_by_the_change(self):
        other = UserFactory()
        other_access = str(RefreshToken.for_user(other).access_token)
        self.change_password()
        self.assertEqual(self.me_status(other_access), 200)

    def test_a_refresh_that_is_not_registered_as_current_is_rejected(self):
        """Con la clave vigente pero sin figurar como vigente del usuario (p. ej. purgado): no rota."""
        orphan = RefreshToken.for_user(self.user)
        OutstandingToken.objects.filter(jti=orphan["jti"]).delete()
        self.assertEqual(self.refresh_status(str(orphan)), 400)

    def test_tokens_without_the_claim_are_rejected(self):
        """Los emitidos antes de activar CHECK_REVOKE_TOKEN no valen: cada persona inicia sesión una vez."""
        legacy = RefreshToken.for_user(self.user)
        del legacy["hash_password"]
        self.assertEqual(self.me_status(str(legacy.access_token)), 401)
        self.assertEqual(self.refresh_status(str(legacy)), 400)


class PasswordStrengthTests(APITestCase):
    """Las dos rutas de cambio aplican los validadores de Django, no solo el largo mínimo."""

    WEAK = ("12345678", "password", "qwertyuiop")

    def test_change_rejects_weak_passwords(self):
        user = UserFactory()
        self.client.force_authenticate(user=user)
        for weak in (*self.WEAK, user.email):
            r = self.client.patch(
                "/api/v1/users/me/password/", {"current_password": PASSWORD, "new_password": weak}, format="json"
            )
            self.assertEqual(r.status_code, 400, weak)
            self.assertIn("new_password", r.data)
        user.refresh_from_db()
        self.assertTrue(user.check_password(PASSWORD))

    def test_reset_rejects_weak_passwords_and_keeps_the_token_usable(self):
        user = UserFactory()
        reset = PasswordReset.issue_for_user(user)
        for weak in (*self.WEAK, user.email):
            r = self.client.post(
                "/api/v1/auth/password-reset/confirm/", {"token": reset.token, "new_password": weak}, format="json"
            )
            self.assertEqual(r.status_code, 400, weak)
            self.assertIn("new_password", r.data)
        reset.refresh_from_db()
        self.assertFalse(reset.used)
        user.refresh_from_db()
        self.assertTrue(user.check_password(PASSWORD))


class ChangePasswordTokensTests(APITestCase):
    """Al cambiar la clave estando dentro, ese dispositivo recibe tokens nuevos y los demás quedan fuera."""

    REFRESH_URL = "/api/v1/auth/token/refresh/"

    def setUp(self):
        self.user = UserFactory()
        self.old_refresh = str(RefreshToken.for_user(self.user))
        self.client.force_authenticate(user=self.user)

    def change(self):
        return self.client.patch(
            "/api/v1/users/me/password/", {"current_password": PASSWORD, "new_password": "NuevaClave123"}, format="json"
        )

    def test_response_carries_new_working_tokens_and_old_ones_fail(self):
        r = self.change()
        self.assertEqual(r.status_code, 200)
        self.assertEqual(set(r.data), {"detail", "access", "refresh"})
        self.assertEqual(AccessToken(r.data["access"])["role"], self.user.role)
        self.assertEqual(RefreshToken(r.data["refresh"])["role"], self.user.role)
        self.client.force_authenticate(user=None)
        self.assertEqual(self.client.post(self.REFRESH_URL, {"refresh": self.old_refresh}, format="json").status_code, 400)
        again = self.client.post(self.REFRESH_URL, {"refresh": r.data["refresh"]}, format="json")
        self.assertEqual(again.status_code, 200)
        # El access nuevo sirve para llamar a la API
        self.client.credentials(HTTP_AUTHORIZATION=f"Bearer {r.data['access']}")
        self.assertEqual(self.client.get("/api/v1/users/me/").status_code, 200)

    def test_reset_does_not_return_tokens(self):
        reset = PasswordReset.issue_for_user(self.user)
        r = self.client.post(
            "/api/v1/auth/password-reset/confirm/", {"token": reset.token, "new_password": "NuevaClave123"}, format="json"
        )
        self.assertEqual(r.status_code, 200)
        self.assertNotIn("refresh", r.data)
        self.assertNotIn("access", r.data)

    def test_wrong_current_password_keeps_sessions(self):
        r = self.client.patch(
            "/api/v1/users/me/password/", {"current_password": "mala", "new_password": "NuevaClave123"}, format="json"
        )
        self.assertEqual(r.status_code, 400)
        self.client.force_authenticate(user=None)
        self.assertEqual(self.client.post(self.REFRESH_URL, {"refresh": self.old_refresh}, format="json").status_code, 200)


class RefreshRegistryTests(APITestCase):
    URL = "/api/v1/auth/token/refresh/"

    def test_refresh_not_registered_as_outstanding_is_rejected(self):
        user = UserFactory()
        token = RefreshToken()
        token["user_id"] = str(user.id)
        r = self.client.post(self.URL, {"refresh": str(token)}, format="json")
        self.assertEqual(r.status_code, 400)

    def test_refresh_registered_for_another_user_is_rejected(self):
        user, other = UserFactory(), UserFactory()
        token = RefreshToken.for_user(other)
        token["user_id"] = str(user.id)
        self.assertEqual(self.client.post(self.URL, {"refresh": str(token)}, format="json").status_code, 400)

    def test_expired_outstanding_tokens_are_not_touched_by_revocation(self):
        from rest_framework_simplejwt.token_blacklist.models import BlacklistedToken, OutstandingToken

        user = UserFactory()
        RefreshToken.for_user(user)
        old = OutstandingToken.objects.create(
            user=user, jti="viejo", token="x", expires_at=timezone.now() - timedelta(days=1)
        )
        self.client.force_authenticate(user=user)
        self.client.patch(
            "/api/v1/users/me/password/", {"current_password": PASSWORD, "new_password": "NuevaClave123"}, format="json"
        )
        self.assertFalse(BlacklistedToken.objects.filter(token=old).exists())

    def test_flush_task_removes_only_expired_tokens_and_is_scheduled_daily(self):
        from django.conf import settings
        from rest_framework_simplejwt.token_blacklist.models import OutstandingToken

        from apps.users.tasks import flush_expired_tokens

        user = UserFactory()
        RefreshToken.for_user(user)
        OutstandingToken.objects.create(user=user, jti="viejo", token="x", expires_at=timezone.now() - timedelta(days=1))
        flush_expired_tokens()
        self.assertEqual(list(OutstandingToken.objects.values_list("user_id", flat=True)), [user.id])
        entry = settings.CELERY_BEAT_SCHEDULE["flush-expired-tokens"]
        self.assertEqual(entry["task"], "apps.users.tasks.flush_expired_tokens")
        self.assertEqual((entry["schedule"].hour, entry["schedule"].minute), ({4}, {0}))


class ProductPasswordRuleTests(APITestCase):
    MESSAGE = "La contraseña debe tener entre 8 y 128 caracteres."

    def test_validator_accepts_and_rejects(self):
        from django.contrib.auth.password_validation import validate_password
        from django.core.exceptions import ValidationError

        validate_password("Zafiro2468x")
        validate_password("frase larga de prueba")  # sin mayúsculas ni números: se acepta
        validate_password("x7Qp" * 2)  # 8
        validate_password("zafiro" + "q" * 122)  # 128
        for bad in ("zafiro7", "zafiro" + "q" * 123):  # 7 y 129
            with self.assertRaises(ValidationError) as ctx:
                validate_password(bad)
            self.assertEqual(ctx.exception.messages, [self.MESSAGE])
        with self.assertRaises(ValidationError):
            validate_password("password")  # común

    def test_help_text_is_the_rule(self):
        from utils.password_validators import ProductPasswordValidator

        self.assertEqual(ProductPasswordValidator().get_help_text(), self.MESSAGE)

    def test_register_rejects_weak_passwords(self):
        payload = {"email": "nueva@test.com", "first_name": "Ana", "last_name": "Mora", "role": "COMPRADOR",
                   "accept_privacy_policy": True}
        for weak in ("corta", "password", "12345678", "a" * 129):
            r = self.client.post("/api/v1/auth/register/", {**payload, "password": weak}, format="json")
            self.assertEqual(r.status_code, 400, weak)
            self.assertIn("password", r.data)
        self.assertFalse(User.objects.filter(email="nueva@test.com").exists())

    def test_register_rejects_password_similar_to_the_email(self):
        payload = {"email": "carolina.mora@test.com", "first_name": "Carolina", "last_name": "Mora",
                   "role": "COMPRADOR", "accept_privacy_policy": True, "password": "Carolina.Mora1"}
        self.assertEqual(self.client.post("/api/v1/auth/register/", payload, format="json").status_code, 400)

    def test_change_and_reset_show_the_rule_message(self):
        user = UserFactory()
        self.client.force_authenticate(user=user)
        r = self.client.patch(
            "/api/v1/users/me/password/", {"current_password": PASSWORD, "new_password": "corta"}, format="json"
        )
        self.assertEqual(r.data["new_password"], [self.MESSAGE])  # un solo mensaje para la clave corta

    def test_reset_rejects_password_similar_to_the_users_email_and_keeps_the_token(self):
        user = UserFactory(email="carolina.mora@test.com", first_name="Carolina")
        reset = PasswordReset.issue_for_user(user)
        r = self.client.post(
            "/api/v1/auth/password-reset/confirm/", {"token": reset.token, "new_password": "Carolina.Mora1"}, format="json"
        )
        self.assertEqual(r.status_code, 400)
        self.assertIn("new_password", r.data)
        reset.refresh_from_db()
        self.assertFalse(reset.used)

    def test_register_accepts_a_long_passphrase_without_capitals_or_digits(self):
        payload = {"email": "frase@test.com", "first_name": "Ana", "last_name": "Mora", "role": "COMPRADOR",
                   "accept_privacy_policy": True, "password": "frase larga de prueba"}
        self.assertEqual(self.client.post("/api/v1/auth/register/", payload, format="json").status_code, 201)


class DeleteLastAdminTests(APITestCase):
    """V-0035: el único administrador activo no puede eliminar su cuenta; con otro administrador, sí."""

    URL = "/api/v1/auth/delete-account/"

    def test_el_unico_administrador_recibe_409_y_su_cuenta_sigue(self):
        admin = AdminUserFactory()
        # Un administrador suspendido no cuenta como quien modera
        AdminUserFactory(is_active=False)
        self.client.force_authenticate(user=admin)
        r = self.client.delete(self.URL, {"password": PASSWORD}, format="json")
        self.assertEqual(r.status_code, 409)
        self.assertEqual(
            (r.data["detail"], r.data["code"]),
            ("Eres el único administrador: crea otro antes de eliminar tu cuenta.", "last_admin"),
        )
        self.assertTrue(User.objects.filter(id=admin.id).exists())

    def test_con_otro_administrador_activo_si_puede(self):
        admin = AdminUserFactory()
        AdminUserFactory()
        self.client.force_authenticate(user=admin)
        with self.assertLogs("apps.users.views", level="INFO"):
            r = self.client.delete(self.URL, {"password": PASSWORD}, format="json")
        self.assertEqual(r.status_code, 204)
        self.assertFalse(User.objects.filter(id=admin.id).exists())
