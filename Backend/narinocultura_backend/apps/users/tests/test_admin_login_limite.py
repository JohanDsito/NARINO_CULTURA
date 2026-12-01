"""El login del panel de Django tiene el mismo límite de intentos por IP que el de la API."""

from django.core.cache import cache
from django.test import TestCase, override_settings

from tests.factories import UserFactory

LOCMEM = {"default": {"BACKEND": "django.core.cache.backends.locmem.LocMemCache", "LOCATION": "admin-login"}}


@override_settings(CACHES=LOCMEM)
class AdminLoginLimitTests(TestCase):
    def setUp(self):
        cache.clear()

    def intento(self, ip="10.0.0.5", clave="mala"):
        return self.client.post(
            "/admin/login/", {"username": "admin@demo.test", "password": clave}, REMOTE_ADDR=ip
        )

    def test_desde_el_intento_21_en_un_minuto_responde_429(self):
        for _ in range(20):
            self.assertEqual(self.intento().status_code, 200)  # el formulario con el error
        respuesta = self.intento()
        self.assertEqual(respuesta.status_code, 429)
        self.assertIn("demasiados intentos", respuesta.content.decode())
        # Otra IP no comparte el límite
        self.assertEqual(self.intento(ip="10.0.0.6").status_code, 200)

    def test_ver_el_formulario_no_cuenta_y_un_login_correcto_sigue_funcionando(self):
        for _ in range(30):
            self.assertEqual(self.client.get("/admin/login/").status_code, 200)
        UserFactory(email="staff@demo.test", is_staff=True, password="Clave-segura-123")
        respuesta = self.client.post(
            "/admin/login/", {"username": "staff@demo.test", "password": "Clave-segura-123"}, REMOTE_ADDR="10.0.0.7"
        )
        self.assertEqual(respuesta.status_code, 302)
