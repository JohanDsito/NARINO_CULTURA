"""El middleware registra en ActivityLog las peticiones que modifican datos de la API."""

from unittest import mock

from django.test import TestCase
from rest_framework.test import APITestCase

from apps.system.models import ActivityLog
from tests.factories import UserFactory

LOGIN = "/api/v1/auth/login/"


class ActivityLogMiddlewareTests(APITestCase):
    def test_registra_las_peticiones_que_modifican_datos(self):
        self.client.post(LOGIN, {"email": "nadie@narino.test", "password": "x"}, format="json")
        registro = ActivityLog.objects.get()
        self.assertEqual(registro.action, f"POST {LOGIN}")
        self.assertEqual(registro.entity_type, "http_request")
        self.assertIsNone(registro.user_id)
        self.assertIn("status_code", registro.metadata)

    def test_guarda_el_usuario_autenticado(self):
        usuario = UserFactory()
        self.client.force_authenticate(user=usuario)
        self.client.patch("/api/v1/users/me/", {"first_name": "Ana"}, format="json")
        self.assertEqual(ActivityLog.objects.get().user_id, usuario.id)

    def test_no_registra_lecturas_ni_rutas_fuera_de_la_api(self):
        self.client.get("/api/v1/events/")
        self.client.post("/health/")
        self.assertFalse(ActivityLog.objects.exists())

    def test_sin_celery_escribe_el_registro_directamente(self):
        with mock.patch("apps.system.tasks.create_activity_log.delay", side_effect=RuntimeError("sin broker")):
            self.client.post(LOGIN, {"email": "nadie@narino.test", "password": "x"}, format="json")
        self.assertEqual(ActivityLog.objects.get().action, f"POST {LOGIN}")

    def test_una_ruta_larga_y_una_ip_que_no_es_ip_no_impiden_el_registro(self):
        ruta = "/api/v1/" + "x" * 400 + "/"
        self.client.post(ruta, {}, format="json", HTTP_X_FORWARDED_FOR="no-es-una-ip", REMOTE_ADDR="10.0.0.9")
        registro = ActivityLog.objects.get()
        self.assertEqual(registro.action, f"POST {ruta}"[:255])
        self.assertEqual(registro.entity_id, ruta[:100])
        self.assertEqual(registro.ip_address, "10.0.0.9")

    def test_si_todo_falla_no_rompe_la_peticion(self):
        with (
            mock.patch("apps.system.tasks.create_activity_log.delay", side_effect=RuntimeError("sin broker")),
            mock.patch("apps.system.models.ActivityLog.objects.create", side_effect=RuntimeError("sin base")),
            self.assertLogs("apps.system", level="WARNING") as logs,
        ):
            respuesta = self.client.post(LOGIN, {"email": "nadie@narino.test", "password": "x"}, format="json")
        self.assertIn(respuesta.status_code, (400, 401))
        self.assertIn("ActivityLog fallback write failed", logs.output[0])


class ActivityLogStrTests(TestCase):
    def test_str_shows_action_and_entity(self):
        registro = ActivityLog(action="POST /api/v1/x/", entity_type="http_request", entity_id="42")
        self.assertEqual(str(registro), "POST /api/v1/x/ - http_request:42")
