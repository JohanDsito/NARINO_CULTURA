"""Registro con un correo que ya existe (CP-EXP-030): mensaje propio en español, sin distinguir mayúsculas.

Antes salía el mensaje por defecto de la restricción `unique` de Django: «Ya existe un/a user con este/a email.».
"""

from rest_framework.test import APITestCase

from apps.users.models import User
from apps.users.serializers import EMAIL_IN_USE_MESSAGE
from tests.factories import AdminUserFactory, UserFactory

REGISTRO = "/api/v1/auth/register/"
CREAR_CUENTA = "/api/v1/admin/users/"


class CorreoRepetidoTests(APITestCase):
    def setUp(self):
        UserFactory(email="ana@demo.test")

    def _registrar(self, email):
        return self.client.post(REGISTRO, {
            "email": email, "password": "Clave-segura-123!", "first_name": "Ana", "last_name": "Mora",
            "role": "COMPRADOR", "accept_privacy_policy": True,
        }, format="json")

    def test_el_mensaje_es_el_mismo_que_ven_la_web_y_la_app(self):
        self.assertEqual(EMAIL_IN_USE_MESSAGE, "Ya existe un usuario con este correo.")

    def test_registro_con_un_correo_registrado_responde_400_con_el_mensaje_propio(self):
        r = self._registrar("ana@demo.test")
        self.assertEqual(r.status_code, 400)
        self.assertEqual([str(m) for m in r.data["email"]], [EMAIL_IN_USE_MESSAGE])
        self.assertEqual(User.objects.filter(email__iexact="ana@demo.test").count(), 1)

    def test_el_mismo_correo_con_otras_mayusculas_tambien_se_rechaza(self):
        r = self._registrar("ANA@Demo.Test")
        self.assertEqual(r.status_code, 400)
        self.assertEqual([str(m) for m in r.data["email"]], [EMAIL_IN_USE_MESSAGE])

    def test_un_correo_nuevo_se_registra(self):
        self.assertEqual(self._registrar("otra@demo.test").status_code, 201)

    def test_el_panel_rechaza_el_correo_con_otras_mayusculas_con_el_mismo_mensaje(self):
        self.client.force_authenticate(user=AdminUserFactory())
        r = self.client.post(CREAR_CUENTA, {
            "email": "Ana@DEMO.test", "first_name": "Ana", "last_name": "Mora", "role": "COMPRADOR",
        }, format="json")
        self.assertEqual(r.status_code, 400)
        self.assertEqual([str(m) for m in r.data["email"]], [EMAIL_IN_USE_MESSAGE])
