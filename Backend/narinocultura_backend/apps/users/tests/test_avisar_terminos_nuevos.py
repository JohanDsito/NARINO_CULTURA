"""V-0037 (G): `manage.py avisar_terminos_nuevos` avisa una sola vez, por correo y en la bandeja, a las cuentas que ya
existían que cambiaron los Términos y la Política de privacidad (Decreto 1377 de 2013, art. 5)."""
from io import StringIO
from unittest.mock import patch

from django.core.management import call_command
from django.test import TestCase, override_settings

from apps.notifications.models import Notification, NotificationLog
from apps.users.tests.test_aceptacion_legal import sin_aceptar
from services.notification_emails import build_notification_email
from tests.factories import UserFactory

TIPO = "TERMINOS_NUEVOS"


def correr(*args):
    salida = StringIO()
    call_command("avisar_terminos_nuevos", *args, stdout=salida)
    return salida.getvalue()


@override_settings(FRONTEND_URL="https://narino.test")
class AvisarTerminosNuevosTests(TestCase):
    def setUp(self):
        self.ana = sin_aceptar(UserFactory(first_name="Ana", email="ana@test.com"))
        self.luis = sin_aceptar(UserFactory(), privacy_policy_version="1.6")
        # Ya aceptó las vigentes (se registró con la 1.15.0) o no puede entrar: no se les avisa
        self.al_dia = UserFactory()
        self.suspendida = sin_aceptar(UserFactory(is_active=False))

    def _logs(self):
        return NotificationLog.objects.filter(notification_type=TIPO)

    def test_sin_enviar_dice_a_cuantos_les_llegaria(self):
        self.assertIn("Le llegaría a 2 cuentas y se reintentarían 0 correos fallidos. Ya avisadas: 0.",
                      correr("--dry-run"))
        self.assertFalse(self._logs().exists())

    def test_correo_y_bandeja_a_cada_cuenta_por_aceptar(self):
        self.assertIn("Aviso enviado a 2 cuentas", correr())
        self.assertEqual({log.user for log in self._logs()}, {self.ana, self.luis})
        aviso = Notification.objects.get(recipient=self.ana, notification_type=TIPO)
        self.assertEqual((aviso.title, aviso.data), ("Actualizamos los términos y la política", {"url": "/terminos"}))
        self.assertIn("versión 1.7", aviso.body)
        correo = build_notification_email(self._logs().get(user=self.ana))
        self.assertEqual(correo.to, "ana@test.com")
        self.assertEqual(correo.subject, "Actualizamos los Términos y la Política de privacidad — Nariño Cultura")
        self.assertEqual(correo.context["name"], "Ana")
        self.assertEqual(correo.context["details"], [
            ("Términos y condiciones", "https://narino.test/terminos"),
            ("Política de privacidad", "https://narino.test/privacidad"),
        ])
        self.assertIn("la entrega de las compras", correo.context["body"])
        self.assertIn("«Tengo un problema»", correo.context["body"])

    def test_una_sola_vez(self):
        correr()
        self.assertIn("Aviso enviado a 0 cuentas y 0 correos fallidos reintentados. Ya avisadas: 2.", correr())
        self.assertEqual(self._logs().count(), 2)
        self.assertEqual(Notification.objects.filter(notification_type=TIPO).count(), 2)

    def test_un_correo_fallido_se_reintenta_sin_repetir_la_bandeja(self):
        correr()
        fallido = self._logs().get(user=self.ana)
        fallido.status = NotificationLog.Status.FALLIDO
        fallido.save()
        self.assertIn("Le llegaría a 0 cuentas y se reintentarían 1 correos fallidos. Ya avisadas: 1.",
                      correr("--dry-run"))
        with patch("apps.notifications.tasks.deliver_notification.delay") as entregar:
            self.assertIn("Aviso enviado a 0 cuentas y 1 correos fallidos reintentados.", correr())
        entregar.assert_called_once_with(str(fallido.id))
        fallido.refresh_from_db()
        self.assertEqual(fallido.status, NotificationLog.Status.PENDIENTE)
        self.assertEqual(self._logs().count(), 2)
        self.assertEqual(Notification.objects.filter(recipient=self.ana, notification_type=TIPO).count(), 1)
