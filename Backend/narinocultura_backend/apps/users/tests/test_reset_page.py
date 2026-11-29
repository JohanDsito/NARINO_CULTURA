"""Página HTML de respaldo para restablecer la clave y el correo que la enlaza."""
from unittest.mock import patch

from django.core import mail
from django.test import Client, TestCase, override_settings
from rest_framework.test import APITestCase
from rest_framework_simplejwt.tokens import RefreshToken

from apps.users.models import PasswordReset
from services.email_service import EmailService
from tests.factories import UserFactory
from utils.money import format_price

PAGE = "/api/v1/auth/password-reset/page/"
PASSWORD = "Test1234!"


class ResetPasswordPageTests(TestCase):
    def setUp(self):
        self.user = UserFactory()
        self.reset = PasswordReset.issue_for_user(self.user)

    def test_get_shows_a_form_with_csrf_and_the_token_prefilled(self):
        r = self.client.get(PAGE, {"token": self.reset.token})
        self.assertEqual(r.status_code, 200)
        html = r.content.decode()
        self.assertIn('name="csrfmiddlewaretoken"', html)
        self.assertIn(f'value="{self.reset.token}"', html)
        self.assertIn('name="new_password"', html)
        self.assertNotIn("<script", html.lower())
        self.assertEqual(r["Referrer-Policy"], "no-referrer")
        self.assertIn("no-store", r["Cache-Control"])

    def test_get_without_token_shows_an_empty_code_field(self):
        r = self.client.get(PAGE)
        self.assertEqual(r.status_code, 200)
        self.assertIn('value=""', r.content.decode())

    def test_token_in_the_url_is_escaped(self):
        r = self.client.get(PAGE, {"token": '"><script>alert(1)</script>'})
        self.assertNotIn("<script>alert(1)", r.content.decode())

    def test_post_changes_the_password_and_closes_sessions(self):
        refresh = str(RefreshToken.for_user(self.user))
        r = self.client.post(PAGE, {"token": self.reset.token, "new_password": "frase larga de prueba"})
        self.assertEqual(r.status_code, 200)
        self.assertIn("Contraseña actualizada", r.content.decode())
        self.user.refresh_from_db()
        self.assertTrue(self.user.check_password("frase larga de prueba"))
        self.reset.refresh_from_db()
        self.assertTrue(self.reset.used)
        again = self.client.post("/api/v1/auth/token/refresh/", {"refresh": refresh}, content_type="application/json")
        self.assertEqual(again.status_code, 400)

    def test_post_with_an_invalid_or_used_token_is_400(self):
        r = self.client.post(PAGE, {"token": "no-existe", "new_password": "frase larga de prueba"})
        self.assertEqual(r.status_code, 400)
        self.assertIn("Token inválido o expirado.", r.content.decode())
        self.client.post(PAGE, {"token": self.reset.token, "new_password": "frase larga de prueba"})
        r = self.client.post(PAGE, {"token": self.reset.token, "new_password": "otra frase larga"})
        self.assertEqual(r.status_code, 400)

    def test_post_with_a_weak_password_keeps_the_token_and_shows_the_rule(self):
        for weak in ("corta", "password", "a" * 129):
            r = self.client.post(PAGE, {"token": self.reset.token, "new_password": weak})
            self.assertEqual(r.status_code, 400, weak)
        self.assertIn("La contraseña debe tener entre 8 y 128 caracteres.", r.content.decode())
        self.assertIn(f'value="{self.reset.token}"', r.content.decode())
        self.reset.refresh_from_db()
        self.assertFalse(self.reset.used)
        self.user.refresh_from_db()
        self.assertTrue(self.user.check_password(PASSWORD))

    def test_post_rejects_a_password_similar_to_the_users_data(self):
        user = UserFactory(email="carolina.mora@test.com", first_name="Carolina")
        reset = PasswordReset.issue_for_user(user)
        r = self.client.post(PAGE, {"token": reset.token, "new_password": "carolina.mora"})
        self.assertEqual(r.status_code, 400)

    def test_post_without_csrf_token_is_rejected(self):
        client = Client(enforce_csrf_checks=True)
        r = client.post(PAGE, {"token": self.reset.token, "new_password": "frase larga de prueba"})
        self.assertEqual(r.status_code, 403)
        self.reset.refresh_from_db()
        self.assertFalse(self.reset.used)

    def test_other_methods_are_not_allowed(self):
        self.assertEqual(self.client.put(PAGE).status_code, 405)


class ResetEmailLinkTests(TestCase):
    def send(self):
        with patch.object(EmailService, "_send_auth_email") as send:
            EmailService.send_password_reset_email("ana@test.com", "TOKEN123", "Ana")
        return send.call_args.kwargs["context"]

    @override_settings(FRONTEND_URL="https://narinocultura.uk", API_BASE_URL="https://api.narinocultura.uk")
    def test_public_web_gets_the_web_link(self):
        self.assertEqual(self.send()["reset_url"], "https://narinocultura.uk/reset-password?token=TOKEN123")

    @override_settings(FRONTEND_URL="http://localhost:5173", API_BASE_URL="https://api.narinocultura.uk")
    def test_without_a_public_web_the_link_goes_to_the_backend_page(self):
        self.assertEqual(
            self.send()["reset_url"], "https://api.narinocultura.uk/api/v1/auth/password-reset/page/?token=TOKEN123"
        )

    @override_settings(FRONTEND_URL="http://localhost:5173", API_BASE_URL="")
    def test_without_api_base_url_it_falls_back_to_the_web_link(self):
        self.assertEqual(self.send()["reset_url"], "http://localhost:5173/reset-password?token=TOKEN123")

    @override_settings(FRONTEND_URL="http://localhost:5173", API_BASE_URL="https://api.narinocultura.uk")
    def test_the_email_always_shows_the_code(self):
        EmailService.send_password_reset_email("ana@test.com", "TOKEN123", "Ana")
        html = mail.outbox[0].alternatives[0][0]
        self.assertIn("o escribe este código en la app:", html)
        self.assertIn("TOKEN123", html)
        self.assertIn("api/v1/auth/password-reset/page/?token=TOKEN123", html)


class ApiResetTests(APITestCase):
    def test_api_reset_still_works_and_reports_invalid_tokens_with_accents(self):
        user = UserFactory()
        reset = PasswordReset.issue_for_user(user)
        url = "/api/v1/auth/password-reset/confirm/"
        bad = self.client.post(url, {"token": "x", "new_password": "frase larga de prueba"}, format="json")
        self.assertEqual((bad.status_code, bad.data["detail"]), (400, "Token inválido o expirado."))
        ok = self.client.post(url, {"token": reset.token, "new_password": "frase larga de prueba"}, format="json")
        self.assertEqual((ok.status_code, ok.data["detail"]), (200, "Contraseña actualizada correctamente."))


class MessagesAndMoneyTests(APITestCase):
    def test_visible_messages_carry_their_accents(self):
        user = UserFactory()
        self.client.force_authenticate(user=user)
        r = self.client.post("/api/v1/auth/logout/", {"refresh": str(RefreshToken.for_user(user))}, format="json")
        self.assertEqual(r.data["detail"], "Sesión cerrada correctamente.")
        r = self.client.patch(
            "/api/v1/users/me/password/", {"current_password": PASSWORD, "new_password": "frase larga de prueba"},
            format="json",
        )
        self.assertEqual(r.data["detail"], "Contraseña actualizada correctamente.")
        self.client.force_authenticate(user=None)
        page = self.client.get("/api/v1/auth/verify-email/")
        self.assertIn("Enlace inválido", page.content.decode())
        self.assertIn("verificación", page.content.decode())

    def test_deleting_the_account_answers_204_without_a_body(self):
        user = UserFactory()
        self.client.force_authenticate(user=user)
        r = self.client.delete("/api/v1/auth/delete-account/", {"password": PASSWORD}, format="json")
        self.assertEqual(r.status_code, 204)
        self.assertEqual(r.content, b"")

    def test_format_price_is_dollar_dots_and_no_currency(self):
        self.assertEqual(format_price("410000"), "$410.000")
        self.assertEqual(format_price(1234567.4), "$1.234.567")
        self.assertEqual(format_price("0"), "$0")
        self.assertEqual(format_price("x"), "")
        self.assertEqual(format_price(None), "")
