"""V-0037 (parte E): para vender hay que tener datos de pago y envíos. Sin ellos no se crea una obra, no se abre una
subasta y el administrador no la publica; la respuesta dice qué falta. Los artistas que ya vendían sin ellos reciben
un aviso y el administrador los ve listados."""
import importlib
from datetime import timedelta
from decimal import Decimal
from io import StringIO

from django.apps import apps as django_apps
from django.core.management import call_command
from django.test import TestCase
from django.utils import timezone
from rest_framework.test import APITestCase

from apps.artists.models import PayoutAccount
from apps.artworks.models import Artwork
from apps.notifications.models import Notification, NotificationLog
from apps.shipping.models import ShippingSettings
from services.notification_emails import build_notification_email
from services.notification_inbox import TIPOS_SIN_BUILDER
from tests.envios import envios, listo_para_vender
from tests.factories import AdminUserFactory, ArtistProfileFactory, ArtworkFactory, UserFactory

migracion = importlib.import_module("apps.shipping.migrations.0003_aviso_de_datos_para_vender")

OBRAS = "/api/v1/artworks/"
SUBASTAS = "/api/v1/auctions/"
FALTAN = "/api/v1/admin/sellers/missing-data/"
AMBOS = "Para vender, primero completa tus datos de pago y tus envíos en tu perfil."
PAGO = "Para vender, primero completa tus datos de pago en tu perfil: así sabemos a dónde transferirte."
ENVIOS = "Para vender, primero configura tus envíos en tu perfil: cómo entregas tus obras y cuánto cobras."


def solo_datos_de_pago(perfil):
    listo_para_vender(perfil)
    ShippingSettings.objects.filter(artist=perfil).delete()


class CrearObraYSubastaTests(APITestCase):
    def setUp(self):
        self.perfil = ArtistProfileFactory()
        self.client.force_authenticate(self.perfil.user)

    def _obra(self):
        return self.client.post(OBRAS, {"title": "Volcán Galeras", "price": "100000"}, format="json")

    def test_la_obra_dice_que_falta_y_se_crea_al_completarlo(self):
        r = self._obra()
        self.assertEqual(r.status_code, 400)
        self.assertEqual((r.data["detail"], r.data["missing"]), (AMBOS, ["payout_account", "shipping"]))
        envios(self.perfil)
        r = self._obra()
        self.assertEqual((r.data["detail"], r.data["missing"]), (PAGO, ["payout_account"]))
        solo_datos_de_pago(self.perfil)
        r = self._obra()
        self.assertEqual((r.data["detail"], r.data["missing"]), (ENVIOS, ["shipping"]))
        self.assertFalse(Artwork.objects.exists())
        envios(self.perfil)
        self.assertEqual(self._obra().status_code, 201)

    def test_en_una_sesion_del_piloto_la_obra_nace_de_prueba_sin_exigir_nada_y_cuenta_para_la_t3(self):
        from apps.pilot.models import PilotSession
        from services.pilot_service import PilotService

        sesion = PilotSession.objects.create(code="P01", profile="Creador", participant=self.perfil.user)
        r = self._obra()
        self.assertEqual(r.status_code, 201, r.data)
        obra = Artwork.objects.get()
        self.assertTrue(obra.is_pilot_test)
        t3 = PilotService.task_evidence("T3", self.perfil.user, sesion.created_at)
        self.assertIn("«Volcán Galeras» se publicó sin imagen", t3["detail"])
        # Terminada la sesión, se exige todo de nuevo
        PilotSession.objects.filter(id=sesion.id).update(finished_at=timezone.now())
        r = self._obra()
        self.assertEqual((r.status_code, r.data["missing"]), (400, ["payout_account", "shipping"]))

    def test_la_subasta_tambien(self):
        obra = ArtworkFactory(artist=self.perfil, status=Artwork.Status.DISPONIBLE)
        ahora = timezone.now()
        datos = {"artwork": str(obra.id), "base_price": "50000", "starts_at": (ahora + timedelta(hours=1)).isoformat(),
                 "ends_at": (ahora + timedelta(days=2)).isoformat()}
        r = self.client.post(SUBASTAS, datos, format="json")
        self.assertEqual(r.status_code, 400)
        self.assertEqual((r.data["detail"], r.data["missing"]), (AMBOS, ["payout_account", "shipping"]))
        listo_para_vender(self.perfil)
        self.assertEqual(self.client.post(SUBASTAS, datos, format="json").status_code, 201, r.data)

    def test_la_subasta_de_una_obra_de_prueba_del_piloto_no_pide_datos_de_pago_pero_si_envios(self):
        obra = ArtworkFactory(artist=self.perfil, status=Artwork.Status.DISPONIBLE, is_pilot_test=True)
        ahora = timezone.now()
        datos = {"artwork": str(obra.id), "base_price": "50000", "starts_at": (ahora + timedelta(hours=1)).isoformat(),
                 "ends_at": (ahora + timedelta(days=2)).isoformat()}
        r = self.client.post(SUBASTAS, datos, format="json")
        self.assertEqual((r.status_code, r.data["detail"], r.data["missing"]), (400, ENVIOS, ["shipping"]))
        envios(self.perfil)
        r = self.client.post(SUBASTAS, datos, format="json")
        self.assertEqual(r.status_code, 201, r.data)


class PublicarObraTests(APITestCase):
    def setUp(self):
        self.obra = ArtworkFactory(status=Artwork.Status.INACTIVA, artist=ArtistProfileFactory(artistic_name="Ana Pérez"))
        self.client.force_authenticate(AdminUserFactory())
        self.url = f"/api/v1/admin/artworks/{self.obra.id}/moderate/"

    def test_el_admin_no_la_publica_y_sabe_por_que(self):
        PayoutAccount.objects.all().delete()
        envios(self.obra.artist)
        r = self.client.patch(self.url, {"status": "DISPONIBLE"}, format="json")
        self.assertEqual(r.status_code, 409)
        self.assertEqual(
            r.data["detail"],
            "Ana Pérez aún no completa sus datos de pago: su obra no se puede publicar a la venta. Ya le avisamos qué le "
            "falta.",
        )
        self.assertEqual(r.data["missing"], ["payout_account"])
        self.obra.refresh_from_db()
        self.assertEqual(self.obra.status, Artwork.Status.INACTIVA)
        self.assertFalse(Notification.objects.filter(notification_type="ARTWORK_APPROVED").exists())
        # Rechazarla sí se puede: no la pone a la venta
        r = self.client.patch(self.url, {"status": "INACTIVA", "reason": "Foto borrosa"}, format="json")
        self.assertEqual(r.status_code, 200)
        listo_para_vender(self.obra.artist)
        self.assertEqual(self.client.patch(self.url, {"status": "DISPONIBLE"}, format="json").status_code, 200)

    def test_una_obra_de_prueba_del_piloto_se_publica_sin_datos_de_pago_pero_no_sin_envios(self):
        Artwork.objects.filter(id=self.obra.id).update(is_pilot_test=True)
        PayoutAccount.objects.all().delete()
        r = self.client.patch(self.url, {"status": "DISPONIBLE"}, format="json")
        self.assertEqual((r.status_code, r.data["missing"]), (409, ["shipping"]))
        envios(self.obra.artist)
        self.assertEqual(self.client.patch(self.url, {"status": "DISPONIBLE"}, format="json").status_code, 200)

    def test_el_mensaje_al_admin_dice_cada_cosa_que_falta(self):
        casos = [((), "sus datos de pago y sus envíos"), (("pago",), "sus envíos")]
        for tiene, falta in casos:
            with self.subTest(falta=falta):
                PayoutAccount.objects.all().delete()
                ShippingSettings.objects.all().delete()
                if tiene:
                    solo_datos_de_pago(self.obra.artist)
                r = self.client.patch(self.url, {"status": "DISPONIBLE"}, format="json")
                self.assertTrue(r.data["detail"].startswith(f"Ana Pérez aún no completa {falta}:"))


class ListaParaElAdminTests(APITestCase):
    def setUp(self):
        self.client.force_authenticate(AdminUserFactory())

    def test_los_que_venden_sin_datos(self):
        ana = ArtistProfileFactory(artistic_name="Ana Pérez")
        ArtworkFactory(artist=ana, status=Artwork.Status.DISPONIBLE)
        ArtworkFactory(artist=ana, status=Artwork.Status.EN_SUBASTA)
        ArtworkFactory(artist=ana, status=Artwork.Status.INACTIVA)
        luis = ArtistProfileFactory(artistic_name="Luis Botina")
        ArtworkFactory(artist=luis, status=Artwork.Status.DISPONIBLE)
        solo_datos_de_pago(luis)
        # Las obras de prueba del piloto no piden datos de pago, pero sí envíos
        marta = ArtistProfileFactory(artistic_name="Marta Prueba")
        ArtworkFactory(artist=marta, status=Artwork.Status.DISPONIBLE, is_pilot_test=True)
        # Completo, sin obras a la venta o solo con obras de prueba y sus envíos: no aparecen
        listo = listo_para_vender(ArtistProfileFactory())
        ArtworkFactory(artist=listo, status=Artwork.Status.DISPONIBLE)
        ArtworkFactory(artist=ArtistProfileFactory(), status=Artwork.Status.VENDIDA)
        prueba_con_envios = envios(ArtistProfileFactory()).artist
        ArtworkFactory(artist=prueba_con_envios, status=Artwork.Status.DISPONIBLE, is_pilot_test=True)
        r = self.client.get(FALTAN)
        self.assertEqual(r.status_code, 200)
        self.assertEqual(
            r.data,
            [
                {"artist_id": str(ana.id), "slug": ana.slug, "artistic_name": "Ana Pérez", "email": ana.user.email,
                 "for_sale_count": 2, "missing": ["payout_account", "shipping"]},
                {"artist_id": str(luis.id), "slug": luis.slug, "artistic_name": "Luis Botina", "email": luis.user.email,
                 "for_sale_count": 1, "missing": ["shipping"]},
                {"artist_id": str(marta.id), "slug": marta.slug, "artistic_name": "Marta Prueba",
                 "email": marta.user.email, "for_sale_count": 1, "missing": ["shipping"]},
            ],
        )

    def test_solo_el_administrador(self):
        self.client.force_authenticate(UserFactory())
        self.assertEqual(self.client.get(FALTAN).status_code, 403)


class AvisoAlActualizarTests(TestCase):
    def _aviso(self, perfil):
        return Notification.objects.filter(recipient=perfil.user, notification_type="DATOS_PARA_VENDER").first()

    def test_avisa_una_vez_a_quien_vende_sin_datos_con_lo_que_le_falta(self):
        sin_nada = ArtistProfileFactory()
        ArtworkFactory(artist=sin_nada, status=Artwork.Status.DISPONIBLE, price=Decimal("1000"))
        ArtworkFactory(artist=sin_nada, status=Artwork.Status.EN_SUBASTA)
        con_pago = ArtistProfileFactory()
        ArtworkFactory(artist=con_pago, status=Artwork.Status.EN_SUBASTA)
        solo_datos_de_pago(con_pago)
        con_envios = ArtistProfileFactory()
        ArtworkFactory(artist=con_envios, status=Artwork.Status.DISPONIBLE)
        envios(con_envios)
        completo = listo_para_vender(ArtistProfileFactory())
        ArtworkFactory(artist=completo, status=Artwork.Status.DISPONIBLE)
        sin_venta = ArtistProfileFactory()
        ArtworkFactory(artist=sin_venta, status=Artwork.Status.INACTIVA)
        # Las obras de prueba del piloto no piden datos de pago, pero sí envíos
        piloto = ArtistProfileFactory()
        ArtworkFactory(artist=piloto, status=Artwork.Status.DISPONIBLE, is_pilot_test=True)
        piloto_con_envios = envios(ArtistProfileFactory()).artist
        ArtworkFactory(artist=piloto_con_envios, status=Artwork.Status.DISPONIBLE, is_pilot_test=True)

        migracion.avisar(django_apps, None)

        aviso = self._aviso(sin_nada)
        self.assertEqual(aviso.title, "Completa tus datos para vender")
        self.assertEqual(
            aviso.body,
            "Desde ahora, para vender hay que tener datos de pago y envíos. Completa tus datos de pago y tus envíos en "
            "tu perfil: mientras tanto, nadie puede pagar tus obras.",
        )
        self.assertEqual(aviso.data, {"url": "/dashboard/profile"})
        self.assertIn("Completa tus envíos en tu perfil", self._aviso(con_pago).body)
        self.assertIn("Completa tus datos de pago en tu perfil", self._aviso(con_envios).body)
        self.assertIn("Completa tus envíos en tu perfil", self._aviso(piloto).body)
        for perfil in (completo, sin_venta, piloto_con_envios):
            self.assertIsNone(self._aviso(perfil))
        self.assertEqual(Notification.objects.filter(notification_type="DATOS_PARA_VENDER").count(), 4)
        # La web y la app lo muestran sin un constructor: lo crea la migración
        self.assertIn("DATOS_PARA_VENDER", TIPOS_SIN_BUILDER)


class CorreoDeDatosParaVenderTests(TestCase):
    """Precisión 4 de V: el aviso también por correo, una sola vez, con `--dry-run` para saber a cuántos llegaría."""

    def setUp(self):
        self.ana = ArtistProfileFactory(artistic_name="Ana Pérez")
        ArtworkFactory(artist=self.ana, status=Artwork.Status.DISPONIBLE)
        ArtworkFactory(artist=self.ana, status=Artwork.Status.EN_SUBASTA)
        self.luis = ArtistProfileFactory(artistic_name="Luis Botina")
        ArtworkFactory(artist=self.luis, status=Artwork.Status.DISPONIBLE)
        solo_datos_de_pago(self.luis)
        completo = listo_para_vender(ArtistProfileFactory())
        ArtworkFactory(artist=completo, status=Artwork.Status.DISPONIBLE)

    def _correr(self, *args):
        out = StringIO()
        call_command("avisar_datos_para_vender", *args, stdout=out)
        return out.getvalue().strip()

    def _correo(self, perfil):
        return build_notification_email(NotificationLog.objects.get(notification_type="DATOS_PARA_VENDER", user=perfil.user))

    def test_dry_run_dice_a_cuantos_y_no_envia_nada(self):
        self.assertEqual(self._correr("--dry-run"), "Le llegaría a 2 artistas. Ya lo recibieron antes: 0. No se envió nada.")
        self.assertFalse(NotificationLog.objects.exists())

    def test_manda_el_correo_con_lo_que_falta_y_una_sola_vez(self):
        self.assertEqual(self._correr(), "Correo enviado a 2 artistas. Ya lo habían recibido: 0.")
        correo = self._correo(self.ana)
        self.assertEqual((correo.to, correo.subject), (self.ana.user.email, "Completa tus datos para vender — Nariño Cultura"))
        self.assertEqual(
            correo.context["body"],
            "Desde ahora, para vender hay que tener datos de pago y envíos. Completa tus datos de pago y tus envíos en "
            "tu perfil: mientras tanto, nadie puede pagar tus obras.",
        )
        self.assertEqual(correo.context["details"], [("Obras a la venta", 2)])
        self.assertTrue(correo.context["url"].endswith("/dashboard/profile#datos-de-pago"))
        self.assertEqual(correo.context["label"], "Completar mis datos")
        luis = self._correo(self.luis)
        self.assertIn("Completa tus envíos en tu perfil", luis.context["body"])
        self.assertTrue(luis.context["url"].endswith("/dashboard/profile#envios"))
        # La bandeja ya lo trae desde la migración: el correo no repite el aviso allí
        self.assertFalse(Notification.objects.filter(notification_type="DATOS_PARA_VENDER").exists())

        # Una nueva artista sin datos sí lo recibe; las dos de antes no lo vuelven a recibir
        nueva = ArtistProfileFactory()
        ArtworkFactory(artist=nueva, status=Artwork.Status.DISPONIBLE)
        envios(nueva)
        self.assertEqual(self._correr("--dry-run"), "Le llegaría a 1 artistas. Ya lo recibieron antes: 2. No se envió nada.")
        self.assertEqual(self._correr(), "Correo enviado a 1 artistas. Ya lo habían recibido: 2.")
        self.assertIn("Completa tus datos de pago en tu perfil", self._correo(nueva).context["body"])
        self.assertEqual(self._correr(), "Correo enviado a 0 artistas. Ya lo habían recibido: 3.")
        self.assertEqual(NotificationLog.objects.filter(notification_type="DATOS_PARA_VENDER").count(), 3)

    def test_un_correo_que_fallo_se_reintenta_y_uno_sin_correo_no(self):
        self._correr()
        NotificationLog.objects.filter(user=self.ana.user).update(status=NotificationLog.Status.FALLIDO)
        NotificationLog.objects.filter(user=self.luis.user).update(status=NotificationLog.Status.SIN_CORREO)
        self.assertEqual(self._correr(), "Correo enviado a 1 artistas. Ya lo habían recibido: 1.")
        self.assertEqual(NotificationLog.objects.filter(user=self.ana.user).count(), 2)
        self.assertEqual(NotificationLog.objects.filter(user=self.luis.user).count(), 1)
