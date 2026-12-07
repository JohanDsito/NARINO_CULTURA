"""RF24 «y si…»: el evento cambia de fecha o de lugar, o se cancela, y sus inscritos se enteran."""

from datetime import timedelta

from django.template.loader import render_to_string
from django.test import override_settings
from django.utils import timezone
from rest_framework.test import APITestCase

from apps.events.models import EventRegistration
from apps.notifications.models import Notification, NotificationLog
from services import avisos_de_evento
from services.notification_emails import build_notification_email
from services.notification_inbox import build_inbox_items
from tests.factories import CulturalManagerFactory, EventFactory, UserFactory

URL = "/api/v1/events/"


@override_settings(FRONTEND_URL="https://narino.test")
class AvisosDeCambioTests(APITestCase):
    def setUp(self):
        self.gestor = CulturalManagerFactory()
        self.evento = EventFactory(organizer=self.gestor, title="Concierto andino")
        self.ana = UserFactory(first_name="Ana", email="ana@narino.test")
        self.luis = UserFactory(email="luis@narino.test")
        for u in (self.ana, self.luis):
            EventRegistration.objects.create(event=self.evento, user=u)
        self.client.force_authenticate(user=self.gestor)

    def avisos(self, tipo):
        return Notification.objects.filter(notification_type=tipo).order_by("recipient__email")

    def test_cambiar_la_fecha_avisa_a_cada_inscrito_y_rearma_su_recordatorio(self):
        EventRegistration.objects.update(reminder_sent_at=timezone.now())
        nueva = self.evento.start_date + timedelta(days=3)
        r = self.client.patch(f"{URL}{self.evento.id}/", {"start_date": nueva.isoformat(),
                                                           "end_date": (nueva + timedelta(hours=2)).isoformat()},
                              format="json")
        self.assertEqual(r.status_code, 200)
        avisos = list(self.avisos("EVENT_CHANGED"))
        self.assertEqual([a.recipient_id for a in avisos], [self.ana.id, self.luis.id])
        self.assertEqual(avisos[0].title, "Tu evento cambió")
        self.assertIn("«Concierto andino» ahora es el", avisos[0].body)
        self.assertIn("en Teatro Imperial, Pasto.", avisos[0].body)
        self.assertEqual(avisos[0].data["url"], f"/events/{self.evento.id}")
        self.assertFalse(EventRegistration.objects.filter(reminder_sent_at__isnull=False).exists())

    def test_cambiar_solo_el_lugar_avisa_sin_tocar_el_recordatorio(self):
        EventRegistration.objects.update(reminder_sent_at=timezone.now())
        self.client.patch(f"{URL}{self.evento.id}/", {"location": "Casa de la Cultura"}, format="json")
        self.assertEqual(self.avisos("EVENT_CHANGED").count(), 2)
        self.assertIn("en Casa de la Cultura.", self.avisos("EVENT_CHANGED").first().body)
        self.assertEqual(EventRegistration.objects.filter(reminder_sent_at__isnull=False).count(), 2)

    def test_cambiar_el_titulo_o_la_descripcion_no_avisa(self):
        self.client.patch(f"{URL}{self.evento.id}/", {"title": "Concierto andino 2026", "description": "Nueva"},
                          format="json")
        self.assertFalse(self.avisos("EVENT_CHANGED").exists())

    def test_cancelar_el_evento_avisa_a_cada_inscrito_aunque_el_evento_ya_no_exista(self):
        r = self.client.delete(f"{URL}{self.evento.id}/")
        self.assertEqual(r.status_code, 204)
        avisos = list(self.avisos("EVENT_CANCELLED"))
        self.assertEqual([a.recipient_id for a in avisos], [self.ana.id, self.luis.id])
        self.assertEqual(avisos[0].title, "Se canceló un evento")
        self.assertIn("«Concierto andino», que era el", avisos[0].body)
        self.assertIn("Tu inscripción quedó sin efecto.", avisos[0].body)
        self.assertEqual(avisos[0].data, {})

    def test_un_evento_sin_publicar_o_ya_terminado_no_avisa(self):
        pasado = EventFactory(organizer=self.gestor, start_date=timezone.now() - timedelta(days=2))
        EventRegistration.objects.create(event=pasado, user=self.ana)
        self.assertEqual(avisos_de_evento.avisar_cancelacion(pasado), 0)
        borrador = EventFactory(organizer=self.gestor, is_published=False)
        self.assertEqual(avisos_de_evento.avisar_cambio(borrador, {"start_date": None, "end_date": None,
                                                                   "location": ""}), 0)
        self.assertFalse(Notification.objects.exists())

    def test_los_correos_dicen_que_cambio_o_que_se_cancelo(self):
        self.client.patch(f"{URL}{self.evento.id}/", {"location": "Casa de la Cultura"}, format="json")
        self.client.delete(f"{URL}{self.evento.id}/")
        cambio = build_notification_email(NotificationLog.objects.get(notification_type="EVENT_CHANGED",
                                                                      user=self.ana))
        self.assertEqual(cambio.to, "ana@narino.test")
        self.assertEqual(cambio.subject, "Cambió la fecha o el lugar: Concierto andino")
        html = render_to_string(cambio.template, cambio.context)
        self.assertIn("Sigues inscrito", html)
        self.assertIn("Casa de la Cultura", html)
        self.assertIn(f"https://narino.test/events/{self.evento.id}", html)
        cancelado = build_notification_email(NotificationLog.objects.get(notification_type="EVENT_CANCELLED",
                                                                         user=self.ana))
        self.assertEqual(cancelado.subject, "Evento cancelado: Concierto andino")
        html = render_to_string(cancelado.template, cancelado.context)
        self.assertIn("tu inscripción quedó sin efecto", html)
        self.assertIn("https://narino.test/events", html)

    def test_sin_fecha_o_sin_destinatario_el_aviso_sigue_siendo_claro(self):
        base = {"event_title": "Feria", "event_id": "x", "user_id": str(self.ana.id)}
        (cambio,) = build_inbox_items("EVENT_CHANGED", base)
        self.assertEqual(cambio.body, "«Feria» ahora es en otra fecha.")
        (cancelado,) = build_inbox_items("EVENT_CANCELLED", base)
        self.assertEqual(cancelado.body, "«Feria» se canceló. Tu inscripción quedó sin efecto.")
        for tipo in ("EVENT_CHANGED", "EVENT_CANCELLED"):
            self.assertEqual(build_inbox_items(tipo, {"event_title": "Feria"}), [])

    def test_si_falla_el_borrado_no_queda_ningun_aviso(self):
        from unittest import mock

        with mock.patch("apps.events.models.Event.delete", side_effect=RuntimeError("boom")), \
                self.assertRaises(RuntimeError):
            self.client.delete(f"{URL}{self.evento.id}/")
        self.assertFalse(self.avisos("EVENT_CANCELLED").exists())
