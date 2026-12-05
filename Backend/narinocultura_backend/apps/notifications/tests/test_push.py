import json
import uuid
from datetime import date
from decimal import Decimal
from unittest.mock import MagicMock, patch

from django.test import TestCase, override_settings
from rest_framework.test import APITestCase

from apps.notifications.models import Notification, PushDevice
from apps.notifications.tasks import send_push
from services import push_service
from services.notification_service import NotificationService
from services.push_service import PushService
from tests.factories import UserFactory

URL = "/api/v1/notifications/devices/"
LLAVE = json.dumps({"type": "service_account", "project_id": "narino-test", "private_key": "no-se-usa"})


def respuesta(status_code, cuerpo=None):
    r = MagicMock(status_code=status_code, text=json.dumps(cuerpo) if cuerpo is not None else "<html>")
    if cuerpo is None:
        r.json.side_effect = ValueError("no es JSON")
    else:
        r.json.return_value = cuerpo
    return r


class SinCacheDeLlave(TestCase):
    """Cada prueba arma su propia sesión con FCM: la llave se lee de la configuración de esa prueba."""

    def setUp(self):
        push_service._session.cache_clear()
        self.addCleanup(push_service._session.cache_clear)


class PushDeviceEndpointTests(APITestCase):
    def setUp(self):
        self.ana = UserFactory()
        self.luis = UserFactory()

    def test_sin_sesion_no_se_registra_un_celular(self):
        self.assertEqual(self.client.post(URL, {"fid": "t1"}, format="json").status_code, 401)

    def test_registra_el_celular_y_no_lo_duplica(self):
        self.client.force_authenticate(self.ana)
        self.assertEqual(self.client.post(URL, {"fid": "t1"}, format="json").status_code, 201)
        self.assertEqual(self.client.post(URL, {"fid": "t1"}, format="json").status_code, 200)
        device = PushDevice.objects.get()
        self.assertEqual((device.user, device.fid, device.platform), (self.ana, "t1", "android"))
        self.assertEqual(str(device), f"{self.ana.id} - android")

    def test_si_otra_cuenta_entra_en_el_mismo_celular_el_fid_pasa_a_ella(self):
        PushDevice.objects.create(user=self.ana, fid="t1")
        self.client.force_authenticate(self.luis)
        self.assertEqual(self.client.post(URL, {"fid": "t1", "platform": "ios"}, format="json").status_code, 200)
        device = PushDevice.objects.get()
        self.assertEqual((device.user, device.platform), (self.luis, "ios"))

    def test_rechaza_un_fid_vacio_o_una_plataforma_desconocida(self):
        self.client.force_authenticate(self.ana)
        self.assertEqual(self.client.post(URL, {"fid": ""}, format="json").status_code, 400)
        self.assertEqual(self.client.post(URL, {"fid": "t1", "platform": "web"}, format="json").status_code, 400)
        self.assertFalse(PushDevice.objects.exists())

    def test_al_cerrar_sesion_quita_su_celular_pero_no_el_de_otra_cuenta(self):
        PushDevice.objects.create(user=self.ana, fid="t-ana")
        PushDevice.objects.create(user=self.luis, fid="t-luis")
        self.client.force_authenticate(self.ana)
        self.assertEqual(self.client.delete(URL, {"fid": "t-luis"}, format="json").status_code, 204)
        self.assertEqual(self.client.delete(URL, {"fid": "t-ana"}, format="json").status_code, 204)
        self.assertEqual(list(PushDevice.objects.values_list("fid", flat=True)), ["t-luis"])
        self.assertEqual(self.client.delete(URL, format="json").status_code, 204)


@override_settings(FIREBASE_CREDENTIALS_JSON="")
class PushApagadoTests(SinCacheDeLlave):
    def test_sin_llave_no_envia_nada(self):
        PushDevice.objects.create(user=UserFactory(), fid="t1")
        self.assertFalse(PushService.enabled())
        self.assertEqual(PushService.send_to_user(PushDevice.objects.get().user_id, "T", "B", {}), 0)

    def test_un_aviso_nuevo_no_encola_push(self):
        with patch("apps.notifications.tasks.send_push.delay") as delay, self.captureOnCommitCallbacks(execute=True):
            NotificationService.send("PROFILE_REMINDER", {"user_id": str(UserFactory().id)})
        delay.assert_not_called()


class LlaveInvalidaTests(SinCacheDeLlave):
    def test_una_llave_que_no_es_json_o_sin_proyecto_apaga_el_push_sin_mostrar_la_llave(self):
        for llave in ["no es json", json.dumps({"type": "service_account"}), json.dumps(["lista"])]:
            push_service._session.cache_clear()
            with self.subTest(llave=llave), override_settings(FIREBASE_CREDENTIALS_JSON=llave):
                with self.assertLogs("services.push", level="ERROR") as logs:
                    self.assertFalse(PushService.enabled())
                self.assertNotIn(llave, "".join(logs.output))


@override_settings(FIREBASE_CREDENTIALS_JSON=LLAVE)
class PushEncendidoTests(SinCacheDeLlave):
    def setUp(self):
        super().setUp()
        self.sesion = MagicMock()
        patcher_cred = patch("google.oauth2.service_account.Credentials.from_service_account_info")
        patcher_ses = patch("google.auth.transport.requests.AuthorizedSession", return_value=self.sesion)
        self.from_info = patcher_cred.start()
        patcher_ses.start()
        self.addCleanup(patcher_cred.stop)
        self.addCleanup(patcher_ses.stop)
        self.ana = UserFactory()

    def test_firma_con_la_cuenta_de_servicio_y_el_permiso_de_mensajeria(self):
        self.assertTrue(PushService.enabled())
        info, kwargs = self.from_info.call_args.args[0], self.from_info.call_args.kwargs
        self.assertEqual(info["project_id"], "narino-test")
        self.assertEqual(kwargs["scopes"], ["https://www.googleapis.com/auth/firebase.messaging"])

    def test_envia_a_cada_celular_y_borra_el_que_ya_no_existe(self):
        PushDevice.objects.create(user=self.ana, fid="vivo")
        PushDevice.objects.create(user=self.ana, fid="desinstalado")
        PushDevice.objects.create(user=UserFactory(), fid="de-otra-cuenta")
        no_existe = {"error": {"status": "NOT_FOUND", "details": [{"errorCode": "UNREGISTERED"}]}}
        self.sesion.post.side_effect = lambda url, json, timeout: (
            respuesta(200, {}) if json["message"]["fid"] == "vivo" else respuesta(404, no_existe)
        )
        enviados = PushService.send_to_user(
            self.ana.id,
            "Te pagamos una venta",
            "Te transferimos $90.000.",
            {"url": "/dashboard/payouts", "n": 3, "x": None, "ids": ["a", "b"], "ok": True},
        )
        self.assertEqual(enviados, 1)
        self.assertEqual(sorted(PushDevice.objects.values_list("fid", flat=True)), ["de-otra-cuenta", "vivo"])
        url, mensaje = self.sesion.post.call_args_list[0].args[0], self.sesion.post.call_args_list[0].kwargs["json"]
        self.assertEqual(url, "https://fcm.googleapis.com/v1/projects/narino-test/messages:send")
        self.assertEqual(
            mensaje["message"]["notification"], {"title": "Te pagamos una venta", "body": "Te transferimos $90.000."}
        )
        # FCM solo acepta textos en data; lo que viene vacío no se manda
        self.assertEqual(
            mensaje["message"]["data"], {"url": "/dashboard/payouts", "n": "3", "ids": '["a", "b"]', "ok": "true"}
        )
        self.assertEqual(mensaje["message"]["android"], {"priority": "high", "notification": {"channel_id": "avisos"}})

    def test_la_tarea_y_el_servicio_juntos_llegan_a_fcm(self):
        """Sin simular send_to_user: en producción el id UUID del aviso hacía fallar todos los push (1.15.1)."""
        PushDevice.objects.create(user=self.ana, fid="vivo")
        self.sesion.post.return_value = respuesta(200, {})
        aviso = Notification.objects.create(
            recipient=self.ana,
            notification_type="TERMINOS_NUEVOS",
            title="Actualizamos los Términos",
            body="Texto",
            data={"url": "/privacidad", "version": 3},
        )
        send_push([str(aviso.id)])
        datos = self.sesion.post.call_args.kwargs["json"]["message"]["data"]
        self.assertEqual(datos["notification_id"], str(aviso.id))
        self.assertEqual(datos["type"], "TERMINOS_NUEVOS")
        self.assertTrue(all(isinstance(valor, str) for valor in datos.values()))

    def test_los_valores_que_json_no_conoce_van_como_texto(self):
        PushDevice.objects.create(user=self.ana, fid="vivo")
        self.sesion.post.return_value = respuesta(200, {})
        uid = uuid.uuid4()
        enviados = PushService.send_to_user(
            self.ana.id, "T", "B", {"id": uid, "total": Decimal("1.50"), "dia": date(2026, 12, 5)}
        )
        self.assertEqual(enviados, 1)
        datos = self.sesion.post.call_args.kwargs["json"]["message"]["data"]
        self.assertEqual(datos, {"id": str(uid), "total": '"1.50"', "dia": '"2026-12-05"'})

    def test_un_fid_mal_formado_se_borra_pero_un_mensaje_mal_armado_no(self):
        PushDevice.objects.create(user=self.ana, fid="t1")
        mal_armado = {"error": {"status": "INVALID_ARGUMENT", "message": "Invalid value at 'message.data'"}}
        with self.assertLogs("services.push", level="ERROR"):
            self.sesion.post.return_value = respuesta(400, mal_armado)
            self.assertEqual(PushService.send_to_user(self.ana.id, "T", "B", {}), 0)
        self.assertTrue(PushDevice.objects.exists())

        fid_malo = {
            "error": {
                "status": "INVALID_ARGUMENT",
                "message": "The registration fid is not a valid Firebase Installation ID",
            }
        }
        self.sesion.post.return_value = respuesta(400, fid_malo)
        self.assertEqual(PushService.send_to_user(self.ana.id, "T", "B", {}), 0)
        self.assertFalse(PushDevice.objects.exists())

    def test_si_fcm_falla_o_no_responde_el_celular_se_conserva(self):
        PushDevice.objects.create(user=self.ana, fid="t1")
        with self.assertLogs("services.push", level="ERROR") as logs:
            self.sesion.post.return_value = respuesta(500)
            self.assertEqual(PushService.send_to_user(self.ana.id, "T", "B", {}), 0)
            self.sesion.post.side_effect = ConnectionError("sin red")
            self.assertEqual(PushService.send_to_user(self.ana.id, "T", "B", {}), 0)
        self.assertEqual(len(logs.output), 2)
        self.assertTrue(PushDevice.objects.exists())

    def test_un_aviso_nuevo_encola_el_push_con_sus_avisos_de_la_bandeja(self):
        with patch("apps.notifications.tasks.send_push.delay") as delay, self.captureOnCommitCallbacks(execute=True):
            NotificationService.send("PROFILE_REMINDER", {"user_id": str(self.ana.id)})
        aviso = Notification.objects.get(recipient=self.ana)
        delay.assert_called_once_with([str(aviso.id)])

    def test_un_registro_sin_avisos_en_la_bandeja_no_encola_push(self):
        with patch("apps.notifications.tasks.send_push.delay") as delay, self.captureOnCommitCallbacks(execute=True):
            NotificationService.send("PROFILE_REMINDER", {})
        delay.assert_not_called()

    def test_la_tarea_lleva_titulo_texto_y_datos_del_aviso_al_celular(self):
        aviso = Notification.objects.create(
            recipient=self.ana,
            notification_type="PAYOUT_PAID",
            title="Te pagamos una venta",
            body="Texto",
            data={"url": "/dashboard/payouts"},
        )
        with patch.object(PushService, "send_to_user") as enviar:
            send_push([str(aviso.id)])
        enviar.assert_called_once_with(
            self.ana.id,
            "Te pagamos una venta",
            "Texto",
            {"url": "/dashboard/payouts", "notification_id": str(aviso.id), "type": "PAYOUT_PAID"},
        )
