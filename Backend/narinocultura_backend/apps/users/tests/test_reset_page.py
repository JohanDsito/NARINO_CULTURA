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
        self.assertEqual(r["Referrer-Policy"], "same-origin")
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
        r = self.client.post(PAGE, {"token": self.reset.token, "new_password": "frase larga de prueba", "confirm_password": "frase larga de prueba"})
        self.assertEqual(r.status_code, 200)
        self.assertIn("Contraseña actualizada", r.content.decode())
        self.user.refresh_from_db()
        self.assertTrue(self.user.check_password("frase larga de prueba"))
        self.reset.refresh_from_db()
        self.assertTrue(self.reset.used)
        again = self.client.post("/api/v1/auth/token/refresh/", {"refresh": refresh}, content_type="application/json")
        self.assertEqual(again.status_code, 400)

    def test_post_with_an_invalid_or_used_token_is_400(self):
        r = self.client.post(PAGE, {"token": "no-existe", "new_password": "frase larga de prueba", "confirm_password": "frase larga de prueba"})
        self.assertEqual(r.status_code, 400)
        self.assertIn("El enlace o el código no es válido o ya venció. Pide uno nuevo.", r.content.decode())
        self.client.post(PAGE, {"token": self.reset.token, "new_password": "frase larga de prueba", "confirm_password": "frase larga de prueba"})
        r = self.client.post(PAGE, {"token": self.reset.token, "new_password": "otra frase larga", "confirm_password": "otra frase larga"})
        self.assertEqual(r.status_code, 400)

    def test_post_with_a_weak_password_keeps_the_token_and_shows_the_rule(self):
        for weak in ("corta", "password", "a" * 129):
            r = self.client.post(PAGE, {"token": self.reset.token, "new_password": weak, "confirm_password": weak})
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
        r = self.client.post(PAGE, {"token": reset.token, "new_password": "carolina.mora", "confirm_password": "carolina.mora"})
        self.assertEqual(r.status_code, 400)

    def test_post_without_csrf_token_is_rejected(self):
        client = Client(enforce_csrf_checks=True)
        r = client.post(PAGE, {"token": self.reset.token, "new_password": "frase larga de prueba", "confirm_password": "frase larga de prueba"})
        self.assertEqual(r.status_code, 403)
        self.reset.refresh_from_db()
        self.assertFalse(self.reset.used)

    @override_settings(CSRF_COOKIE_SECURE=True, SESSION_COOKIE_SECURE=True)
    def test_https_form_round_trip_with_csrf_enforced(self):
        import re

        client = Client(enforce_csrf_checks=True)
        page = client.get(PAGE, {"token": self.reset.token}, secure=True)
        self.assertIn("csrftoken", page.cookies)
        csrf = re.search(r'name="csrfmiddlewaretoken" value="([^"]+)"', page.content.decode()).group(1)
        data = {"token": self.reset.token, "new_password": "frase larga de prueba",
                "confirm_password": "frase larga de prueba", "csrfmiddlewaretoken": csrf}
        r = client.post(PAGE, data, secure=True, HTTP_ORIGIN="https://testserver")
        self.assertEqual(r.status_code, 200)
        self.assertIn("Contraseña actualizada", r.content.decode())
        # Sin el token CSRF sigue rechazado
        again = Client(enforce_csrf_checks=True).post(PAGE, {**data, "csrfmiddlewaretoken": ""}, secure=True,
                                                      HTTP_ORIGIN="https://testserver")
        self.assertEqual(again.status_code, 403)

    def test_confirmation_must_match(self):
        for confirm in ("otra frase larga", ""):
            r = self.client.post(PAGE, {"token": self.reset.token, "new_password": "frase larga de prueba",
                                        "confirm_password": confirm})
            self.assertEqual(r.status_code, 400)
            self.assertIn("Las contraseñas no coinciden.", r.content.decode())
        self.reset.refresh_from_db()
        self.assertFalse(self.reset.used)
        self.assertIn("Repite la contraseña", self.client.get(PAGE).content.decode())

    def test_other_methods_are_not_allowed(self):
        self.assertEqual(self.client.put(PAGE).status_code, 405)


class BackendPagesLookTests(TestCase):
    """Las páginas del backend que abre un correo tienen la marca de la web, no un HTML suelto."""

    def setUp(self):
        self.user = UserFactory()
        self.reset = PasswordReset.issue_for_user(self.user)

    def test_reset_page_has_the_brand_and_shows_the_password_rule_before_typing(self):
        html = self.client.get(PAGE, {"token": self.reset.token}).content.decode()
        self.assertIn('<span class="mark" aria-hidden="true">N</span>Nariño Cultura', html)
        self.assertIn("--azul-fill:#0055FF", html)
        self.assertIn('aria-describedby="regla"', html)
        self.assertIn('<p class="hint" id="regla">La contraseña debe tener entre 8 y 128 caracteres.</p>', html)
        self.assertNotIn("{%", html)

    @override_settings(FRONTEND_URL="https://narinocultura.uk")
    def test_with_a_public_web_the_brand_and_the_done_page_link_to_it(self):
        r = self.client.post(PAGE, {"token": self.reset.token, "new_password": "frase larga de prueba", "confirm_password": "frase larga de prueba"})
        html = r.content.decode()
        self.assertIn('<a class="brand" href="https://narinocultura.uk">', html)
        self.assertIn('<a class="btn" href="https://narinocultura.uk/login">Iniciar sesión</a>', html)

    @override_settings(FRONTEND_URL="http://localhost:5173")
    def test_without_a_public_web_there_are_no_links_to_it(self):
        r = self.client.post(PAGE, {"token": self.reset.token, "new_password": "frase larga de prueba", "confirm_password": "frase larga de prueba"})
        html = r.content.decode()
        self.assertIn("Contraseña actualizada", html)
        self.assertIn('<p class="brand">', html)
        self.assertNotIn("localhost", html)
        self.assertNotIn('class="btn"', html)


class VerifyEmailPageTests(TestCase):
    """El enlace directo del correo de verificación abre una página con la marca."""

    URL = "/api/v1/auth/verify-email/"

    @override_settings(FRONTEND_URL="https://narinocultura.uk")
    def test_a_valid_link_activates_the_account_and_offers_the_login(self):
        from apps.users.models import EmailVerification

        user = UserFactory(is_verified=False)
        verification = EmailVerification.issue_for_user(user)
        r = self.client.get(self.URL, {"token": verification.token})
        html = r.content.decode()
        self.assertEqual(r.status_code, 200)
        self.assertIn("<title>Correo verificado · Nariño Cultura</title>", html)
        self.assertIn("<h1>Correo verificado</h1>", html)
        self.assertIn("Tu cuenta fue activada correctamente. Ya puedes iniciar sesión.", html)
        self.assertIn('<a class="btn" href="https://narinocultura.uk/login">Ir a iniciar sesión</a>', html)
        user.refresh_from_db()
        self.assertTrue(user.is_verified)

    def test_a_used_or_unknown_link_says_so_with_the_glossary_message(self):
        r = self.client.get(self.URL, {"token": "no-existe"})
        self.assertEqual(r.status_code, 400)
        self.assertIn("<h1>No se pudo verificar</h1>", r.content.decode())
        self.assertIn("El enlace o el código no es válido o ya venció. Pide uno nuevo.", r.content.decode())

    def test_a_link_without_its_code_is_invalid(self):
        r = self.client.get(self.URL)
        self.assertEqual(r.status_code, 400)
        self.assertIn("<h1>Enlace inválido</h1>", r.content.decode())
        self.assertIn('<span class="mark" aria-hidden="true">N</span>', r.content.decode())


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

    def test_without_any_public_address_there_is_no_link_only_the_code(self):
        for frontend, api in (("http://localhost:5173", ""), ("http://localhost:5173", "http://localhost:8000"),
                              ("http://narinocultura.uk", "https://localhost:8000"), ("", "")):
            with override_settings(FRONTEND_URL=frontend, API_BASE_URL=api):
                self.assertEqual(self.send()["reset_url"], "", (frontend, api))

    @override_settings(FRONTEND_URL="http://localhost:5173", API_BASE_URL="http://localhost:8000")
    def test_email_without_a_link_has_no_button_and_still_shows_the_code(self):
        EmailService.send_password_reset_email("ana@test.com", "TOKEN123", "Ana")
        html = mail.outbox[0].alternatives[0][0]
        self.assertIn("Escribe este código en la app:", html)
        self.assertIn("TOKEN123", html)
        self.assertNotIn("Crear nueva contraseña", html)
        self.assertNotIn("href=", html.split("TOKEN123")[0].split("<body")[-1])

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
        self.assertEqual((bad.status_code, bad.data["detail"]), (400, "El enlace o el código no es válido o ya venció. Pide uno nuevo."))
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


class ResetThrottleTests(APITestCase):
    @override_settings(CACHES={"default": {"BACKEND": "django.core.cache.backends.locmem.LocMemCache", "LOCATION": "reset-throttle"}})
    def test_confirm_endpoint_is_rate_limited(self):
        from django.core.cache import cache

        cache.clear()
        codes = [
            self.client.post("/api/v1/auth/password-reset/confirm/", {"token": f"t{i}", "new_password": "frase larga de prueba"},
                             format="json").status_code
            for i in range(11)
        ]
        self.assertEqual(codes, [400] * 10 + [429])

    @override_settings(CACHES={"default": {"BACKEND": "django.core.cache.backends.locmem.LocMemCache", "LOCATION": "reset-throttle-2"}})
    def test_login_and_confirm_do_not_share_their_quota(self):
        from django.core.cache import cache

        cache.clear()
        login = [self.client.post("/api/v1/auth/login/", {"email": "a@test.com", "password": "x"}, format="json").status_code
                 for _ in range(20)]
        self.assertEqual(set(login), {400})  # 20 por minuto, ninguno limitado
        self.assertEqual(self.client.post("/api/v1/auth/login/", {"email": "a@test.com", "password": "x"}, format="json").status_code, 429)
        r = self.client.post("/api/v1/auth/password-reset/confirm/", {"token": "t", "new_password": "frase larga de prueba"}, format="json")
        self.assertEqual(r.status_code, 400)  # el cupo de confirmar sigue intacto
