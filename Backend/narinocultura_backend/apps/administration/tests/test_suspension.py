"""V-0037 (G): los Términos prometen que al suspender una cuenta se le avisa la razón. Suspender pide la razón y le
manda un correo a la persona (ya no puede entrar a ver la bandeja)."""
from rest_framework.test import APITestCase

from apps.administration.serializers import RAZON_DE_LA_SUSPENSION
from apps.notifications.models import Notification, NotificationLog
from services.notification_emails import build_notification_email
from tests.factories import AdminUserFactory, UserFactory

USERS_URL = "/api/v1/admin/users/"
RAZON = "Publicaste obras que no son tuyas."


class SuspenderTests(APITestCase):
    def setUp(self):
        self.client.force_authenticate(AdminUserFactory())
        self.user = UserFactory(first_name="Rosa", email="rosa@test.com")
        self.url = f"{USERS_URL}{self.user.id}/"

    def _correos(self):
        return NotificationLog.objects.filter(notification_type="CUENTA_SUSPENDIDA")

    def test_sin_razon_no_suspende(self):
        for cuerpo in ({"is_active": False}, {"is_active": False, "suspension_reason": "   "}):
            r = self.client.patch(self.url, cuerpo, format="json")
            self.assertEqual((r.status_code, r.data["suspension_reason"]), (400, [RAZON_DE_LA_SUSPENSION]))
        self.user.refresh_from_db()
        self.assertTrue(self.user.is_active)
        self.assertFalse(self._correos().exists())

    def test_con_la_razon_suspende_y_le_manda_el_correo(self):
        r = self.client.patch(self.url, {"is_active": False, "suspension_reason": f"  {RAZON} "}, format="json")
        self.assertEqual(r.status_code, 200, r.data)
        self.assertNotIn("suspension_reason", r.data)
        self.user.refresh_from_db()
        self.assertFalse(self.user.is_active)
        log = self._correos().get()
        self.assertEqual(log.user, self.user)
        self.assertEqual(log.payload, {"user_email": "rosa@test.com", "user_name": "Rosa", "reason": RAZON})
        correo = build_notification_email(log)
        self.assertEqual((correo.to, correo.subject), ("rosa@test.com", "Suspendimos tu cuenta de Nariño Cultura"))
        self.assertEqual(correo.context["details"], [("Razón", RAZON)])
        self.assertIn("escríbenos a narinocultura@gmail.com", correo.context["body"])
        self.assertEqual(correo.context["url"], "mailto:narinocultura@gmail.com")
        # La persona ya no puede entrar: no se deja en la bandeja
        self.assertFalse(Notification.objects.filter(notification_type="CUENTA_SUSPENDIDA").exists())

    def test_una_cuenta_ya_suspendida_no_pide_razon_ni_recibe_otro_correo(self):
        self.user.is_active = False
        self.user.save()
        r = self.client.patch(self.url, {"is_active": False, "first_name": "Rosa María"}, format="json")
        self.assertEqual(r.status_code, 200, r.data)
        self.assertFalse(self._correos().exists())

    def test_reactivar_o_cambiar_otro_dato_no_pide_razon(self):
        self.assertEqual(self.client.patch(self.url, {"role": "ARTISTA"}, format="json").status_code, 200)
        self.user.is_active = False
        self.user.save()
        self.assertEqual(self.client.patch(self.url, {"is_active": True}, format="json").status_code, 200)
        self.assertFalse(self._correos().exists())

    def test_si_la_suspension_no_procede_no_sale_el_correo(self):
        admin = AdminUserFactory()
        self.client.force_authenticate(admin)
        r = self.client.patch(f"{USERS_URL}{admin.id}/", {"is_active": False, "suspension_reason": RAZON},
                              format="json")
        self.assertEqual((r.status_code, r.data["code"]), (400, "admin_self_change"))
        self.assertFalse(self._correos().exists())
