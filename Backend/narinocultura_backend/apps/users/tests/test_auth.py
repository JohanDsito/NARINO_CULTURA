from unittest.mock import patch

from django.conf import settings
from django.utils import timezone
from rest_framework.test import APITestCase

from apps.users.models import EmailVerification, PasswordReset, User
from apps.users.serializers import PRIVACY_REQUIRED_MESSAGE
from tests.factories import AdminUserFactory, UserFactory


class RegisterTests(APITestCase):
    def _register(self, **overrides):
        payload = {
            "email": "new@test.com",
            "password": "StrongPass123!",
            "first_name": "Test",
            "last_name": "User",
            "role": "COMPRADOR",
            "accept_privacy_policy": True,
        }
        payload.update(overrides)
        return self.client.post("/api/v1/auth/register/", payload, format="json")

    def test_register_creates_unverified_user(self):
        r = self._register()
        self.assertEqual(r.status_code, 201)
        user = User.objects.get(email="new@test.com")
        self.assertFalse(user.is_verified)
        self.assertTrue(EmailVerification.objects.filter(user=user, used=False).exists())

    def test_register_stores_the_policy_version_and_the_acceptance_time(self):
        before = timezone.now()

        r = self._register()

        self.assertEqual(r.status_code, 201)
        user = User.objects.get(email="new@test.com")
        self.assertEqual(user.privacy_policy_version, settings.PRIVACY_POLICY_VERSION)
        self.assertGreaterEqual(user.privacy_accepted_at, before)
        self.assertLessEqual(user.privacy_accepted_at, timezone.now())

    def test_register_without_accepting_the_policy_is_rejected_and_creates_nothing(self):
        for overrides in ({"accept_privacy_policy": False}, {"accept_privacy_policy": None}):
            r = self._register(**overrides)
            self.assertEqual(r.status_code, 400, overrides)
            self.assertEqual([str(m) for m in r.data["accept_privacy_policy"]], [PRIVACY_REQUIRED_MESSAGE], overrides)
        self.assertFalse(User.objects.filter(email="new@test.com").exists())

    def test_register_with_the_field_missing_is_rejected_with_a_message_for_old_apps(self):
        payload = {"email": "new@test.com", "password": "StrongPass123!", "role": "COMPRADOR"}

        r = self.client.post("/api/v1/auth/register/", payload, format="json")

        self.assertEqual(r.status_code, 400)
        self.assertEqual([str(m) for m in r.data["accept_privacy_policy"]], [PRIVACY_REQUIRED_MESSAGE])
        self.assertIn("Actualiza la app", PRIVACY_REQUIRED_MESSAGE)
        self.assertFalse(User.objects.filter(email="new@test.com").exists())

    def test_the_acceptance_cannot_be_forged_through_other_fields(self):
        r = self._register(privacy_policy_version="9.9", privacy_accepted_at="2000-01-01T00:00:00Z")

        self.assertEqual(r.status_code, 201)
        user = User.objects.get(email="new@test.com")
        self.assertEqual(user.privacy_policy_version, settings.PRIVACY_POLICY_VERSION)
        self.assertGreater(user.privacy_accepted_at.year, 2000)

    def test_accounts_created_outside_the_registration_form_have_no_acceptance_record(self):
        user = User.objects.create_user(email="otra@test.com", password="StrongPass123!")

        self.assertEqual(user.privacy_policy_version, "")
        self.assertIsNone(user.privacy_accepted_at)
        self.assertEqual(user.terms_version, "")
        self.assertIsNone(user.terms_accepted_at)

    def test_register_duplicate_email_fails(self):
        UserFactory(email="dup@test.com")
        r = self._register(email="dup@test.com")
        self.assertEqual(r.status_code, 400)

    def test_register_invalid_role_fails(self):
        r = self._register(role="SUPERUSER")
        self.assertEqual(r.status_code, 400)

    def test_register_weak_password_fails(self):
        r = self._register(password="123")
        self.assertEqual(r.status_code, 400)


class EmailVerificationTests(APITestCase):
    def setUp(self):
        self.user = User.objects.create_user(
            email="verify@test.com",
            password="StrongPass123!",
            role="COMPRADOR",
            is_verified=False,
        )
        self.verification = EmailVerification.issue_for_user(self.user)

    def test_verify_email_via_post(self):
        r = self.client.post(
            "/api/v1/auth/verify-email/",
            {"token": self.verification.token},
            format="json",
        )
        self.assertEqual(r.status_code, 200)
        self.user.refresh_from_db()
        self.assertTrue(self.user.is_verified)

    def test_verify_email_via_get_link(self):
        r = self.client.get(f"/api/v1/auth/verify-email/?token={self.verification.token}")
        self.assertEqual(r.status_code, 200)
        self.user.refresh_from_db()
        self.assertTrue(self.user.is_verified)

    def test_verify_invalid_token_fails(self):
        r = self.client.post("/api/v1/auth/verify-email/", {"token": "bad-token"}, format="json")
        self.assertEqual(r.status_code, 400)

    def test_verify_expired_token_fails(self):
        self.verification.expires_at = timezone.now() - timezone.timedelta(hours=1)
        self.verification.save()
        r = self.client.post(
            "/api/v1/auth/verify-email/",
            {"token": self.verification.token},
            format="json",
        )
        self.assertEqual(r.status_code, 400)


class LoginTests(APITestCase):
    def setUp(self):
        self.user = UserFactory(email="login@test.com", is_verified=True)
        self.user.set_password("StrongPass123!")
        self.user.save()

    def test_login_returns_tokens(self):
        r = self.client.post(
            "/api/v1/auth/login/",
            {"email": "login@test.com", "password": "StrongPass123!"},
            format="json",
        )
        self.assertEqual(r.status_code, 200)
        self.assertIn("access", r.data)
        self.assertIn("refresh", r.data)

    def _entrar(self):
        return self.client.post(
            "/api/v1/auth/login/", {"email": "login@test.com", "password": "StrongPass123!"}, format="json"
        )

    def test_login_guarda_el_ultimo_acceso(self):
        # El panel muestra el último acceso y el piloto confirma con él que el participante inició sesión (T1)
        self.assertIsNone(self.user.last_login)
        antes = timezone.now()
        self.assertEqual(self._entrar().status_code, 200)
        self.user.refresh_from_db()
        self.assertGreaterEqual(self.user.last_login, antes)

    def test_sin_update_last_login_no_lo_toca(self):
        with self.settings(SIMPLE_JWT={**settings.SIMPLE_JWT, "UPDATE_LAST_LOGIN": False}):
            self.assertEqual(self._entrar().status_code, 200)
        self.user.refresh_from_db()
        self.assertIsNone(self.user.last_login)

    def test_un_intento_fallido_no_lo_toca(self):
        self.client.post("/api/v1/auth/login/", {"email": "login@test.com", "password": "Mala123456!"}, format="json")
        self.user.refresh_from_db()
        self.assertIsNone(self.user.last_login)

    def test_login_unverified_user_fails(self):
        unverified = UserFactory(email="unverified@test.com", is_verified=False)
        unverified.set_password("StrongPass123!")
        unverified.save()
        r = self.client.post(
            "/api/v1/auth/login/",
            {"email": "unverified@test.com", "password": "StrongPass123!"},
            format="json",
        )
        self.assertNotEqual(r.status_code, 200)

    def test_login_wrong_password_fails(self):
        r = self.client.post(
            "/api/v1/auth/login/",
            {"email": "login@test.com", "password": "WrongPassword!"},
            format="json",
        )
        self.assertNotEqual(r.status_code, 200)


class PasswordResetTests(APITestCase):
    def setUp(self):
        self.user = UserFactory(email="reset@test.com", is_verified=True)
        self.user.set_password("OldPass123!")
        self.user.save()

    def test_request_reset_for_existing_email(self):
        r = self.client.post(
            "/api/v1/auth/password-reset/",
            {"email": "reset@test.com"},
            format="json",
        )
        self.assertEqual(r.status_code, 200)
        self.assertTrue(PasswordReset.objects.filter(user=self.user, used=False).exists())

    def test_request_reset_for_nonexistent_email_returns_200(self):
        r = self.client.post(
            "/api/v1/auth/password-reset/",
            {"email": "nobody@test.com"},
            format="json",
        )
        # Should not reveal whether email exists
        self.assertEqual(r.status_code, 200)

    def test_confirm_reset_changes_password(self):
        reset = PasswordReset.issue_for_user(self.user)
        r = self.client.post(
            "/api/v1/auth/password-reset/confirm/",
            {"token": reset.token, "new_password": "NewSecure456!"},
            format="json",
        )
        self.assertEqual(r.status_code, 200)
        self.user.refresh_from_db()
        self.assertTrue(self.user.check_password("NewSecure456!"))

    def test_confirm_reset_invalid_token_fails(self):
        r = self.client.post(
            "/api/v1/auth/password-reset/confirm/",
            {"token": "bad-token", "new_password": "NewSecure456!"},
            format="json",
        )
        self.assertEqual(r.status_code, 400)


class GestorCulturalRegistrationRestrictionTests(APITestCase):
    """Ensure privileged roles cannot self-register."""

    def _register(self, role):
        return self.client.post(
            "/api/v1/auth/register/",
            {"email": f"{role.lower()}@test.com", "password": "StrongPass123!", "first_name": "Xavier", "last_name": "Yepes", "role": role, "accept_privacy_policy": True},
            format="json",
        )

    def test_register_as_gestor_cultural_fails(self):
        r = self._register("GESTOR_CULTURAL")
        self.assertEqual(r.status_code, 400)
        self.assertFalse(User.objects.filter(role="GESTOR_CULTURAL").exists())

    def test_register_as_administrador_fails(self):
        r = self._register("ADMINISTRADOR")
        self.assertEqual(r.status_code, 400)
        self.assertFalse(User.objects.filter(role="ADMINISTRADOR").exists())

    def test_register_as_artista_succeeds(self):
        r = self._register("ARTISTA")
        self.assertEqual(r.status_code, 201)

    def test_register_as_comprador_succeeds(self):
        r = self._register("COMPRADOR")
        self.assertEqual(r.status_code, 201)


class AdminCreateUserTests(APITestCase):
    """Admin endpoint to create users with any role, including GESTOR_CULTURAL."""

    def setUp(self):
        self.admin = AdminUserFactory()
        self.client.credentials(HTTP_AUTHORIZATION=f"Bearer {self._get_token(self.admin)}")

    def _get_token(self, user):
        from rest_framework_simplejwt.tokens import RefreshToken
        return str(RefreshToken.for_user(user).access_token)

    def _payload(self, **overrides):
        data = {"email": "gestor@narino.gov", "first_name": "María", "last_name": "López", "role": "GESTOR_CULTURAL"}
        data.update(overrides)
        return data

    @patch("apps.administration.views.EmailService.send_admin_created_account_email")
    def test_admin_creates_gestor_cultural(self, mock_email):
        mock_email.return_value = type("R", (), {"ok": True})()
        r = self.client.post("/api/v1/admin/users/", self._payload(), format="json")
        self.assertEqual(r.status_code, 201)
        self.assertEqual(r.data["role"], "GESTOR_CULTURAL")
        user = User.objects.get(email="gestor@narino.gov")
        self.assertTrue(user.is_verified)
        mock_email.assert_called_once()

    @patch("apps.administration.views.EmailService.send_admin_created_account_email")
    def test_admin_creates_administrador(self, mock_email):
        mock_email.return_value = type("R", (), {"ok": True})()
        r = self.client.post("/api/v1/admin/users/", self._payload(email="admin2@test.com", role="ADMINISTRADOR"), format="json")
        self.assertEqual(r.status_code, 201)
        self.assertEqual(r.data["role"], "ADMINISTRADOR")

    def test_nonadmin_cannot_create_user(self):
        buyer = UserFactory(email="buyer@test.com", role="COMPRADOR")
        self.client.credentials(HTTP_AUTHORIZATION=f"Bearer {self._get_token(buyer)}")
        r = self.client.post("/api/v1/admin/users/", self._payload(), format="json")
        self.assertEqual(r.status_code, 403)

    def test_unauthenticated_cannot_create_user(self):
        self.client.credentials()
        r = self.client.post("/api/v1/admin/users/", self._payload(), format="json")
        self.assertEqual(r.status_code, 401)

    @patch("apps.administration.views.EmailService.send_admin_created_account_email")
    def test_duplicate_email_fails(self, mock_email):
        mock_email.return_value = type("R", (), {"ok": True})()
        UserFactory(email="gestor@narino.gov")
        r = self.client.post("/api/v1/admin/users/", self._payload(), format="json")
        self.assertEqual(r.status_code, 400)


class FullAuthFlowTests(APITestCase):
    """Integration test for the complete happy path."""

    def test_register_verify_login_logout(self):
        # 1. Register
        r = self.client.post(
            "/api/v1/auth/register/",
            {"email": "flow@test.com", "password": "Flow1234!", "first_name": "Flor", "last_name": "Lopez", "role": "COMPRADOR", "accept_privacy_policy": True},
            format="json",
        )
        self.assertEqual(r.status_code, 201)

        # 2. Verify email
        user = User.objects.get(email="flow@test.com")
        token = EmailVerification.objects.get(user=user, used=False).token
        self.client.post("/api/v1/auth/verify-email/", {"token": token}, format="json")

        # 3. Login
        r = self.client.post(
            "/api/v1/auth/login/",
            {"email": "flow@test.com", "password": "Flow1234!"},
            format="json",
        )
        self.assertEqual(r.status_code, 200)
        refresh = r.data["refresh"]
        access = r.data["access"]

        # 4. Access protected endpoint
        self.client.credentials(HTTP_AUTHORIZATION=f"Bearer {access}")
        r = self.client.get("/api/v1/users/me/")
        self.assertEqual(r.status_code, 200)

        # 5. Logout
        r = self.client.post("/api/v1/auth/logout/", {"refresh": refresh}, format="json")
        self.assertEqual(r.status_code, 200)


class JWTRoleClaimTests(APITestCase):
    """Verify that JWT tokens include the 'role' claim."""

    def setUp(self):
        self.user = UserFactory(email="jwt@test.com", role="ARTISTA", is_verified=True)
        self.user.set_password("StrongPass123!")
        self.user.save()

    def test_jwt_includes_role_claim(self):
        """Login should return JWT with 'role' claim."""
        r = self.client.post(
            "/api/v1/auth/login/",
            {"email": "jwt@test.com", "password": "StrongPass123!"},
            format="json",
        )
        self.assertEqual(r.status_code, 200)

        # Decode JWT to check role claim
        import jwt
        from django.conf import settings

        token = r.data["access"]
        decoded = jwt.decode(token, settings.SECRET_KEY, algorithms=["HS256"])

        self.assertIn("role", decoded)
        self.assertEqual(decoded["role"], "ARTISTA")

    def test_jwt_role_claim_for_different_roles(self):
        """Different roles should be included in JWT."""
        roles = ["COMPRADOR", "GESTOR_CULTURAL", "ADMINISTRADOR"]

        for role in roles:
            user = UserFactory(email=f"user-{role}@test.com", role=role, is_verified=True)
            user.set_password("StrongPass123!")
            user.save()

            r = self.client.post(
                "/api/v1/auth/login/",
                {"email": f"user-{role}@test.com", "password": "StrongPass123!"},
                format="json",
            )
            self.assertEqual(r.status_code, 200)

            import jwt
            from django.conf import settings

            token = r.data["access"]
            decoded = jwt.decode(token, settings.SECRET_KEY, algorithms=["HS256"])
            self.assertEqual(decoded["role"], role)


class DeleteAccountTests(APITestCase):
    """Test account deletion functionality."""

    def setUp(self):
        self.user = UserFactory(email="delete@test.com", is_verified=True)
        self.user.set_password("StrongPass123!")
        self.user.save()

    def _get_token(self, user):
        from rest_framework_simplejwt.tokens import RefreshToken
        return str(RefreshToken.for_user(user).access_token)

    def test_delete_account_requires_authentication(self):
        """Delete account endpoint requires authentication."""
        r = self.client.delete(
            "/api/v1/auth/delete-account/",
            {"password": "StrongPass123!"},
            format="json",
        )
        self.assertEqual(r.status_code, 401)

    def test_delete_account_requires_password(self):
        """Delete account requires password confirmation."""
        token = self._get_token(self.user)
        self.client.credentials(HTTP_AUTHORIZATION=f"Bearer {token}")

        r = self.client.delete("/api/v1/auth/delete-account/", {}, format="json")
        self.assertEqual(r.status_code, 400)
        self.assertIn("contraseña", r.data["detail"].lower())

    def test_delete_account_with_wrong_password_fails(self):
        """Delete account with wrong password should fail."""
        token = self._get_token(self.user)
        self.client.credentials(HTTP_AUTHORIZATION=f"Bearer {token}")

        r = self.client.delete(
            "/api/v1/auth/delete-account/",
            {"password": "WrongPassword!"},
            format="json",
        )
        self.assertEqual(r.status_code, 400)

    def test_delete_account_with_correct_password_succeeds(self):
        """Delete account with correct password should succeed."""
        token = self._get_token(self.user)
        self.client.credentials(HTTP_AUTHORIZATION=f"Bearer {token}")

        user_id = self.user.id

        r = self.client.delete(
            "/api/v1/auth/delete-account/",
            {"password": "StrongPass123!"},
            format="json",
        )
        self.assertEqual(r.status_code, 204)

        # Verify user is deleted
        self.assertFalse(User.objects.filter(id=user_id).exists())

    def test_deleted_account_cannot_login(self):
        """After deletion, user cannot login with same credentials."""
        # First delete
        token = self._get_token(self.user)
        self.client.credentials(HTTP_AUTHORIZATION=f"Bearer {token}")

        r = self.client.delete(
            "/api/v1/auth/delete-account/",
            {"password": "StrongPass123!"},
            format="json",
        )
        self.assertEqual(r.status_code, 204)

        # Try to login with deleted account
        self.client.credentials()  # Clear auth
        r = self.client.post(
            "/api/v1/auth/login/",
            {"email": "delete@test.com", "password": "StrongPass123!"},
            format="json",
        )
        # El login responde 400 ante credenciales inválidas (ver LoginTests)
        self.assertEqual(r.status_code, 400)


class ChangePasswordTests(APITestCase):
    def setUp(self):
        self.user = UserFactory()
        self.client.force_authenticate(user=self.user)

    def _change(self, method, current="Test1234!"):
        payload = {"current_password": current, "new_password": "NuevaClave123!"}
        return getattr(self.client, method)("/api/v1/users/me/password/", payload, format="json")

    def test_change_password_with_post(self):
        r = self._change("post")
        self.assertEqual(r.status_code, 200)
        self.user.refresh_from_db()
        self.assertTrue(self.user.check_password("NuevaClave123!"))

    def test_change_password_with_patch(self):
        r = self._change("patch")
        self.assertEqual(r.status_code, 200)

    def test_change_password_wrong_current_fails(self):
        r = self._change("post", current="incorrecta")
        self.assertEqual(r.status_code, 400)
        self.user.refresh_from_db()
        self.assertTrue(self.user.check_password("Test1234!"))


class RegisterNamesTests(APITestCase):
    URL = "/api/v1/auth/register/"

    def payload(self, **overrides):
        data = {"email": "nombres@test.com", "password": "StrongPass123!", "first_name": "Ana", "last_name": "Mora",
                "role": "COMPRADOR", "accept_privacy_policy": True}
        data.update(overrides)
        return {k: v for k, v in data.items() if v is not None}

    def test_missing_last_name_asks_old_apps_to_update(self):
        r = self.client.post(self.URL, self.payload(last_name=None), format="json")
        self.assertEqual(r.status_code, 400)
        self.assertEqual([str(m) for m in r.data["last_name"]], ["Actualiza la app para registrarte: falta el apellido."])
        r = self.client.post(self.URL, {**self.payload(), "last_name": None}, format="json")
        self.assertEqual([str(m) for m in r.data["last_name"]], ["Actualiza la app para registrarte: falta el apellido."])

    def test_missing_first_name_asks_old_apps_to_update(self):
        r = self.client.post(self.URL, self.payload(first_name=None), format="json")
        self.assertEqual([str(m) for m in r.data["first_name"]], ["Actualiza la app para registrarte: falta el nombre."])

    def test_names_need_at_least_two_characters(self):
        for field, label in (("first_name", "nombre"), ("last_name", "apellido")):
            for value in ("A", "", "  "):
                r = self.client.post(self.URL, self.payload(**{field: value}), format="json")
                self.assertEqual(r.status_code, 400, (field, value))
                self.assertEqual([str(m) for m in r.data[field]], [f"El {label} debe tener al menos 2 caracteres."])
        self.assertFalse(User.objects.filter(email="nombres@test.com").exists())

    def test_two_character_names_are_accepted(self):
        r = self.client.post(self.URL, self.payload(first_name="Al", last_name="Wu"), format="json")
        self.assertEqual(r.status_code, 201)


class LoginUnverifiedCodeTests(APITestCase):
    def test_unverified_login_keeps_the_message_and_adds_a_stable_code(self):
        from tests.factories import UserFactory

        user = UserFactory(is_verified=False)
        r = self.client.post("/api/v1/auth/login/", {"email": user.email, "password": "Test1234!"}, format="json")
        self.assertEqual(r.status_code, 400)
        self.assertEqual([str(m) for m in r.data["non_field_errors"]], ["Debe verificar su email antes de iniciar sesión."])
        self.assertEqual(r.data["code"], "email_not_verified")

    def test_other_login_errors_have_no_code(self):
        from tests.factories import UserFactory

        user = UserFactory()
        r = self.client.post("/api/v1/auth/login/", {"email": user.email, "password": "mala"}, format="json")
        self.assertEqual(r.status_code, 400)
        self.assertNotIn("code", r.data)


class PhoneValidationTests(APITestCase):
    MESSAGE = "Escribe un teléfono válido (7 a 15 dígitos)"

    def payload(self, **overrides):
        data = {"email": "tel@test.com", "password": "StrongPass123!", "first_name": "Ana", "last_name": "Mora",
                "role": "COMPRADOR", "accept_privacy_policy": True}
        data.update(overrides)
        return data

    def test_register_accepts_valid_or_missing_phone(self):
        for i, phone in enumerate(("3001234567", "+57 300 123-4567", "1234567", "1" * 15, "")):
            r = self.client.post("/api/v1/auth/register/", self.payload(email=f"ok{i}@test.com", phone=phone), format="json")
            self.assertEqual(r.status_code, 201, phone)
        r = self.client.post("/api/v1/auth/register/", self.payload(email="sin@test.com"), format="json")
        self.assertEqual(r.status_code, 201)

    def test_register_rejects_invalid_phone(self):
        for phone in ("123456", "1" * 16, "abc12345", "300(123)4567", "300.123.4567", "-------", "+++++++", "+57 300 123 4567 8901"):
            r = self.client.post("/api/v1/auth/register/", self.payload(phone=phone), format="json")
            self.assertEqual(r.status_code, 400, phone)
            self.assertEqual([str(m) for m in r.data["phone"]], [self.MESSAGE])

    def test_profile_validates_phone_too(self):
        from tests.factories import UserFactory

        user = UserFactory()
        self.client.force_authenticate(user=user)
        self.assertEqual(self.client.patch("/api/v1/users/me/", {"phone": "3001234567"}, format="json").status_code, 200)
        self.assertEqual(self.client.patch("/api/v1/users/me/", {"phone": ""}, format="json").status_code, 200)
        r = self.client.patch("/api/v1/users/me/", {"phone": "12"}, format="json")
        self.assertEqual(r.status_code, 400)
        self.assertEqual([str(m) for m in r.data["phone"]], [self.MESSAGE])
        user.refresh_from_db()
        self.assertEqual(user.phone, "")


class PhoneRuleTests(APITestCase):
    def test_validator_needs_between_7_and_15_digits(self):
        from rest_framework import serializers

        from utils.phone import PHONE_MESSAGE, validate_optional_phone

        for ok in ("", "1234567", "+57 300 123 4567", "1" * 15, "123-456-7"):
            self.assertEqual(validate_optional_phone(ok), ok)
        for bad in ("-------", "       ", "+++++++", "123456", "1" * 16, "12 34 56 -+", "a1234567"):
            with self.assertRaises(serializers.ValidationError, msg=bad) as ctx:
                validate_optional_phone(bad)
            self.assertEqual([str(m) for m in ctx.exception.detail], [PHONE_MESSAGE])

    def test_admin_serializers_validate_phone_too(self):
        from tests.factories import AdminUserFactory, UserFactory

        admin = AdminUserFactory()
        target = UserFactory()
        self.client.force_authenticate(user=admin)
        create = {"email": "nuevo.admin@test.com", "first_name": "Ana", "last_name": "Mora", "role": "COMPRADOR"}
        for bad in ("-------", "+++++++", "123"):
            r = self.client.post("/api/v1/admin/users/", {**create, "phone": bad}, format="json")
            self.assertEqual(r.status_code, 400, bad)
            self.assertEqual([str(m) for m in r.data["phone"]], ["Escribe un teléfono válido (7 a 15 dígitos)"])
            r = self.client.patch(f"/api/v1/admin/users/{target.id}/", {"phone": bad}, format="json")
            self.assertEqual(r.status_code, 400, bad)
            self.assertIn("phone", r.data)
        target.refresh_from_db()
        self.assertEqual(target.phone, "")
        ok = self.client.patch(f"/api/v1/admin/users/{target.id}/", {"phone": "+57 300 123 4567"}, format="json")
        self.assertEqual(ok.status_code, 200)
