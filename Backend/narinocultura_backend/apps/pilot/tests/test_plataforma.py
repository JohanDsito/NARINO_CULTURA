"""#515: el piloto completo dentro de la plataforma. T8 y T9, el QR de un solo uso, el observador y el código solos,
el consentimiento con firma, el cuestionario con el SUS, y los datos personales y de pago de prueba que se borran."""

import base64
import io
from datetime import timedelta
from unittest.mock import patch

from django.utils import timezone
from PIL import Image
from rest_framework.test import APITestCase

from apps.artists.models import PayoutAccount
from apps.pilot.models import PilotIncident, PilotResponse, PilotSession, PilotTask
from services.pilot_guide_service import PilotGuide
from services.pilot_response_service import (
    CONSENTIMIENTO,
    DATOS_PAGO_PRUEBA,
    ITEMS_SUS,
    PilotAnswers,
    sus_interpretation,
    sus_score,
)
from tests.factories import AdminUserFactory, ArtistProfileFactory, UserFactory

SESIONES = "/api/v1/admin/pilot/sessions/"


def png(ancho=300, alto=120, formato="PNG"):
    buffer = io.BytesIO()
    Image.new("RGB", (ancho, alto), "white").save(buffer, format=formato)
    return buffer.getvalue()


def data_url(crudo, tipo="image/png"):
    return f"data:{tipo};base64,{base64.b64encode(crudo).decode()}"


CONSENTIMIENTO_OK = {
    "autorizo": True,
    "nombre": "Ana Pérez",
    "documento": "1085123456",
    "nombreEnDocumento": False,
    "fotos": "Autorizo fotos sin mi cara",
}
SUS_OK = [4, 2, 5, 1, 4, 2, 5, 1, 4, 2]
RESPUESTAS_OK = {
    "municipio": "Pasto",
    "usoApps": "Medio",
    "minObra": "30",
    "minEvento": "45,5",
    "minMusico": 60,
    "minVenta": "",
    "sus": SUS_OK,
    "util": "Sí",
    "utilPorque": "Me ahorra tiempo.",
    "usaria": "Tal vez",
    "masUtil": "El afiche con IA.",
}


def hace(segundos):
    return timezone.now() - timedelta(seconds=segundos)


class CreacionTests(APITestCase):
    def setUp(self):
        self.admin = AdminUserFactory(first_name="Valery", last_name="Rosero")
        self.client.force_authenticate(self.admin)

    def test_el_codigo_es_el_siguiente_libre_y_el_observador_quien_crea_la_sesion(self):
        PilotGuide.create(code="P01", profile="Gestor", client="Web", created_by=None)
        PilotGuide.create(code="P03", profile="Gestor", client="Web", created_by=None)
        r = self.client.post(SESIONES, {"profile": "Gestor", "client": "Web", "code": "P09", "observer": "Otro"})
        self.assertEqual((r.data["code"], r.data["observer"]), ("P02", "Valery Rosero"))
        self.assertEqual(self.client.post(SESIONES, {"profile": "Gestor"}).data["code"], "P04")

    def test_con_los_99_codigos_usados_pide_borrar_una_sesion(self):
        for n in range(1, 100):
            PilotSession.objects.create(code=f"P{n:02d}", profile="Gestor")
        r = self.client.post(SESIONES, {"profile": "Gestor"})
        self.assertEqual(r.status_code, 400)
        self.assertEqual(r.data["code"], "Ya se usaron los 99 códigos de participante: borra una sesión para crear otra.")

    def test_si_otra_consola_toma_el_mismo_codigo_se_puede_reintentar(self):
        PilotGuide.create(code="P01", profile="Gestor", client="Web", created_by=None)
        with patch.object(PilotGuide, "next_code", return_value="P01"):
            r = self.client.post(SESIONES, {"profile": "Gestor"})
        self.assertEqual(r.status_code, 400)
        self.assertEqual(r.data["code"], "Se creó otra sesión al mismo tiempo. Vuelve a intentarlo.")

    def test_nombre_del_observador(self):
        sin_nombre = AdminUserFactory(first_name="", last_name="", email="consola@demo.test")
        sesion = PilotGuide.create(profile="Gestor", client="Web", created_by=sin_nombre)
        self.assertEqual(PilotGuide.observer_name(sesion), "consola@demo.test")
        # Las sesiones de antes de #515 conservan el que se escribió a mano
        antigua = PilotSession.objects.create(code="P50", profile="Gestor", observer="Johan")
        self.assertEqual(PilotGuide.observer_name(antigua), "Johan")

    def test_la_consola_trae_el_token_del_qr_sin_respuestas_ni_incidentes(self):
        datos = self.client.post(SESIONES, {"profile": "Comprador"}).data
        sesion = PilotSession.objects.get()
        self.assertEqual(datos["link_token"], sesion.link_token)
        self.assertGreaterEqual(len(sesion.link_token), 40)
        self.assertFalse(datos["link_used"])
        self.assertEqual((datos["incidents"], datos["response"]), ([], None))
        self.assertEqual({t["note"] for t in datos["tasks"]}, {""})
        self.assertFalse(datos["consented"])


class EnlaceTests(APITestCase):
    def setUp(self):
        self.sesion = PilotGuide.create(profile="Creador", client="App Android", created_by=None)
        self.url = f"/api/v1/pilot/link/{self.sesion.link_token}/"

    def test_el_enlace_sirve_una_sola_vez_y_devuelve_el_codigo_de_ingreso(self):
        r = self.client.post(self.url)
        self.assertEqual(r.status_code, 200)
        self.assertEqual((r.data["join_code"], r.data["code"]), (self.sesion.join_code, "P01"))
        self.assertNotIn("link_token", r.data)
        self.sesion.refresh_from_db()
        self.assertIsNotNone(self.sesion.link_used_at)

        otra = self.client.post(self.url)
        self.assertEqual(otra.status_code, 404)
        self.assertIn("ya se usó o venció", otra.data["detail"])
        # El código de 6 letras sigue de respaldo
        self.assertEqual(self.client.get(f"/api/v1/pilot/{self.sesion.join_code}/").status_code, 200)

    def test_vencido_o_inventado_no_sirve(self):
        PilotSession.objects.filter(pk=self.sesion.pk).update(created_at=timezone.now() - timedelta(hours=13))
        self.assertEqual(self.client.post(self.url).status_code, 404)
        self.assertEqual(self.client.post("/api/v1/pilot/link/inventado/").status_code, 404)

    def test_la_consola_ve_que_ya_se_uso(self):
        self.client.post(self.url)
        self.client.force_authenticate(AdminUserFactory())
        self.assertTrue(self.client.get(f"{SESIONES}{self.sesion.id}/").data["link_used"])


class ConsentimientoTests(APITestCase):
    def setUp(self):
        self.sesion = PilotGuide.create(profile="Creador", client="Web", created_by=None)
        self.url = f"/api/v1/pilot/{self.sesion.join_code}/"

    def firmar(self, **cambios):
        return self.client.post(
            f"{self.url}consent/", {**CONSENTIMIENTO_OK, "firma": data_url(png()), **cambios}, format="json"
        )

    def test_sin_consentimiento_no_arranca_la_t1(self):
        r = self.client.post(f"{self.url}start/")
        self.assertEqual((r.status_code, r.data["detail"]), (409, "Primero lea y firme el consentimiento informado."))

    def test_firmado_guarda_los_datos_sin_devolverlos_y_deja_empezar(self):
        r = self.firmar()
        self.assertEqual(r.status_code, 200, r.data)
        self.assertTrue(r.data["consented"])
        self.assertFalse(r.data["answered"])
        for dato in ("Ana Pérez", "1085123456", "full_name", "document", "signature"):
            self.assertNotIn(dato, str(r.data))
        respuesta = PilotResponse.objects.get(session=self.sesion)
        self.assertEqual((respuesta.full_name, respuesta.document), ("Ana Pérez", "1085123456"))
        self.assertEqual((respuesta.name_in_document, respuesta.photos), (False, "Autorizo fotos sin mi cara"))
        self.assertEqual(bytes(respuesta.signature), png())
        self.assertEqual(self.client.post(f"{self.url}start/").status_code, 200)

        otra = self.firmar()
        self.assertEqual((otra.status_code, otra.data["detail"]), (409, "El consentimiento ya está firmado."))

    def test_pide_cada_dato(self):
        r = self.client.post(f"{self.url}consent/", {"documento": "1 2"}, format="json")
        self.assertEqual(r.status_code, 400)
        self.assertEqual(
            set(r.data), {"autorizo", "nombre", "documento", "nombreEnDocumento", "fotos", "firma"}
        )
        self.assertEqual(r.data["nombre"], "Escriba su nombre completo.")
        self.assertEqual(r.data["firma"], "Firme en el recuadro.")
        largo = self.firmar(nombre="A" * 151)
        self.assertEqual(largo.data["nombre"], "Use máximo 150 caracteres.")
        # Un cuerpo que no es un objeto se trata como vacío
        self.assertEqual(self.client.post(f"{self.url}consent/", [1], format="json").status_code, 400)
        self.assertFalse(PilotResponse.objects.exists())

    def test_la_firma_tiene_que_ser_un_png_dibujado(self):
        malas = {
            "base64 roto": "data:image/png;base64,@@@",
            "demasiado pesada": data_url(b"\x89PNG" + b"0" * 300_001),
            "no es imagen": data_url(b"no soy una imagen"),
            "jpeg": data_url(png(formato="JPEG")),
            "enorme": data_url(png(ancho=2001, alto=10)),
        }
        for caso, firma in malas.items():
            r = self.firmar(firma=firma)
            self.assertEqual(r.data["firma"], "La firma no se pudo leer. Bórrela y firme otra vez.", caso)


class CuestionarioTests(APITestCase):
    def setUp(self):
        self.sesion = PilotGuide.create(profile="Comprador", client="Web", created_by=None)
        self.url = f"/api/v1/pilot/{self.sesion.join_code}/answers/"

    def consentir(self):
        PilotResponse.objects.create(session=self.sesion, consented_at=timezone.now())

    def terminar(self):
        PilotSession.objects.filter(pk=self.sesion.pk).update(started_at=hace(600), finished_at=hace(10))

    def responder(self, **cambios):
        return self.client.post(self.url, {**RESPUESTAS_OK, **cambios}, format="json")

    def test_los_textos_son_los_del_formato(self):
        datos = self.client.get("/api/v1/pilot/questionnaire/").data
        self.assertEqual(datos["consent_text"], CONSENTIMIENTO)
        self.assertEqual(datos["sus_items"], list(ITEMS_SUS))
        self.assertEqual(datos["questions"]["util"], "¿La plataforma le sería útil para su actividad?")
        self.assertEqual(datos["comparison"]["Comprador"], ["minMusico"])
        self.assertEqual(datos["comparison"]["Más de uno"], ["minObra", "minEvento", "minMusico", "minVenta"])

    def test_va_despues_del_consentimiento_y_de_las_tareas_y_una_sola_vez(self):
        sin_consentimiento = self.responder()
        self.assertEqual(sin_consentimiento.status_code, 409)
        self.consentir()
        self.assertEqual(self.responder().data["detail"], "El cuestionario se responde al terminar las tareas.")
        self.terminar()
        r = self.responder()
        self.assertEqual(r.status_code, 200, r.data)
        self.assertTrue(r.data["answered"])
        self.assertEqual(self.responder().data["detail"], "Sus respuestas ya están guardadas. ¡Gracias!")

    def test_guarda_solo_las_actividades_de_su_perfil(self):
        self.consentir()
        self.terminar()
        self.responder()
        respuesta = PilotResponse.objects.get()
        # Comprador: solo «encontrar un músico»; lo demás no se le pregunta
        self.assertEqual(
            [respuesta.minutes_artwork, respuesta.minutes_event, respuesta.minutes_musician, respuesta.minutes_sale],
            [None, None, 60, None],
        )
        self.assertEqual((respuesta.municipality, respuesta.app_usage, respuesta.sus), ("Pasto", "Medio", SUS_OK))
        self.assertEqual((respuesta.useful, respuesta.would_use, respuesta.would_use_why), ("Sí", "Tal vez", ""))

    def test_valida_cada_respuesta(self):
        self.consentir()
        self.terminar()
        r = self.client.post(self.url, {"minMusico": "-1", "sus": [1, 2, 3], "utilPorque": "x" * 2001}, format="json")
        self.assertEqual(r.status_code, 400)
        self.assertEqual(set(r.data), {"municipio", "usoApps", "minMusico", "sus", "util", "usaria", "utilPorque"})
        self.assertEqual(r.data["minMusico"], "Escriba solo el número de minutos.")
        self.assertEqual(r.data["sus"], "Responda las 10 afirmaciones con un número del 1 al 5.")
        for malo in ("muchos", "NaN", "100000"):
            self.assertEqual(self.responder(minMusico=malo).data["minMusico"], "Escriba solo el número de minutos.")
        self.assertFalse(PilotResponse.objects.get().answered_at)

    def test_minutos_con_coma_en_el_perfil_que_los_tiene(self):
        sesion = PilotGuide.create(profile="Más de uno", client="Web", created_by=None)
        PilotResponse.objects.create(session=sesion, consented_at=timezone.now())
        PilotSession.objects.filter(pk=sesion.pk).update(finished_at=timezone.now())
        self.client.post(f"/api/v1/pilot/{sesion.join_code}/answers/", RESPUESTAS_OK, format="json")
        respuesta = PilotResponse.objects.get(session=sesion)
        self.assertEqual((float(respuesta.minutes_event), respuesta.minutes_sale), (45.5, None))


class SusTests(APITestCase):
    def test_puntaje_e_interpretacion_como_en_el_excel(self):
        self.assertEqual(sus_score(SUS_OK), 85.0)
        self.assertEqual(sus_score([3] * 10), 50.0)
        self.assertEqual(sus_score([1, 5] * 5), 0.0)
        for incompleto in (None, [3] * 9, [3] * 9 + [6], [3] * 9 + ["3"]):
            self.assertIsNone(sus_score(incompleto))
        self.assertEqual(
            [sus_interpretation(p) for p in (None, 49.9, 50, 69.9, 70)],
            ["", "No aceptable", "Marginal", "Marginal", "Aceptable"],
        )


class DatosPersonalesTests(APITestCase):
    def setUp(self):
        self.admin = AdminUserFactory()
        self.sesion = PilotGuide.create(profile="Gestor", client="Web", created_by=self.admin)
        PilotResponse.objects.create(
            session=self.sesion, consented_at=timezone.now(), full_name="Ana Pérez", document="1085123456",
            signature=png(), sus=SUS_OK, municipality="Pasto", minutes_event=30,
        )

    def test_solo_un_administrador_los_ve_y_los_borra_todos_de_una_vez(self):
        self.client.force_authenticate(UserFactory())
        self.assertEqual(self.client.delete("/api/v1/admin/pilot/personal-data/").status_code, 403)

        self.client.force_authenticate(self.admin)
        respuesta = self.client.get(f"{SESIONES}{self.sesion.id}/").data["response"]
        self.assertEqual((respuesta["full_name"], respuesta["document"]), ("Ana Pérez", "1085123456"))
        self.assertTrue(respuesta["has_signature"])
        self.assertNotIn("signature", respuesta)
        self.assertEqual((respuesta["sus_score"], respuesta["sus_interpretation"]), (85.0, "Aceptable"))
        self.assertEqual(respuesta["minutes"], {"minObra": None, "minEvento": 30.0, "minMusico": None, "minVenta": None})

        self.assertEqual(self.client.delete("/api/v1/admin/pilot/personal-data/").data, {"erased": 1})
        respuesta = self.client.get(f"{SESIONES}{self.sesion.id}/").data["response"]
        self.assertEqual((respuesta["full_name"], respuesta["document"]), ("", ""))
        self.assertFalse(respuesta["has_signature"])
        self.assertTrue(respuesta["personal_data_erased"])
        # Las cifras con el código se quedan; borrar otra vez no cuenta nada
        self.assertEqual((respuesta["sus_score"], respuesta["municipality"]), (85.0, "Pasto"))
        self.assertEqual(self.client.delete("/api/v1/admin/pilot/personal-data/").data, {"erased": 0})

    def test_sin_respuesta_la_vista_es_nula(self):
        self.assertIsNone(PilotAnswers.admin_view(None))
        self.assertEqual(str(PilotResponse.objects.get()), "Respuestas de P01")


class NotasEIncidentesTests(APITestCase):
    def setUp(self):
        self.client.force_authenticate(AdminUserFactory())
        self.sesion = PilotGuide.create(profile="Comprador", client="Web", created_by=None)
        self.base = f"{SESIONES}{self.sesion.id}/"

    def test_la_nota_de_cada_tarea_queda_en_la_sesion(self):
        r = self.client.put(f"{self.base}notes/T5/", {"note": "  Dudó con el carrito. "}, format="json")
        self.assertEqual(r.data, {"task": "T5", "note": "Dudó con el carrito."})
        detalle = self.client.get(self.base).data
        self.assertEqual(next(t["note"] for t in detalle["tasks"] if t["id"] == "T5"), "Dudó con el carrito.")
        self.assertEqual(self.client.put(f"{self.base}notes/T5/", {"note": "x" * 1001}, format="json").status_code, 400)
        # Una tarea que no es de su perfil no existe en la sesión
        self.assertEqual(self.client.put(f"{self.base}notes/T2/", {"note": "x"}, format="json").status_code, 404)

    def test_incidentes_se_agregan_se_validan_y_se_borran(self):
        r = self.client.post(
            f"{self.base}incidents/",
            {"task": "t5", "module": "Carrito", "what": "No vio el botón de pagar.", "severity": 2},
            format="json",
        )
        self.assertEqual(r.status_code, 201, r.data)
        incidente = PilotIncident.objects.get()
        self.assertEqual((incidente.task, incidente.severity), ("T5", 2))
        sin_tarea = self.client.post(f"{self.base}incidents/", {"what": "Se cayó el wifi.", "severity": 1}, format="json")
        self.assertEqual(sin_tarea.status_code, 201)
        detalle = self.client.get(self.base).data
        self.assertEqual([i["what"] for i in detalle["incidents"]], ["No vio el botón de pagar.", "Se cayó el wifi."])

        malo = self.client.post(
            f"{self.base}incidents/", {"task": "T99", "module": "m" * 81, "what": "", "severity": 4}, format="json"
        )
        self.assertEqual(set(malo.data), {"task", "module", "what", "severity"})

        self.assertEqual(self.client.delete(f"{self.base}incidents/{incidente.id}/").status_code, 204)
        self.assertEqual(PilotIncident.objects.count(), 1)

    def test_solo_un_administrador(self):
        self.client.force_authenticate(UserFactory())
        self.assertEqual(self.client.put(f"{self.base}notes/T1/", {"note": "x"}, format="json").status_code, 403)
        self.assertEqual(self.client.post(f"{self.base}incidents/", {}, format="json").status_code, 403)


class DatosDePagoDePruebaTests(APITestCase):
    def setUp(self):
        self.client.force_authenticate(AdminUserFactory())

    def cuenta(self, perfil):
        return PayoutAccount.objects.create(artist=perfil, **DATOS_PAGO_PRUEBA)

    def test_la_consola_muestra_los_datos_ficticios(self):
        self.assertEqual(self.client.get("/api/v1/admin/pilot/test-payout/").data, DATOS_PAGO_PRUEBA)

    def test_borra_solo_los_de_las_cuentas_del_piloto(self):
        participante = ArtistProfileFactory()
        ajeno = ArtistProfileFactory()
        self.cuenta(participante)
        self.cuenta(ajeno)
        sesion = PilotGuide.create(profile="Creador", client="Web", created_by=None)
        PilotGuide.link(sesion, participante.user)
        PilotGuide.create(profile="Gestor", client="Web", created_by=None)  # sin cuenta enlazada

        self.assertEqual(self.client.delete("/api/v1/admin/pilot/test-payout/").data, {"deleted": 1})
        self.assertEqual(list(PayoutAccount.objects.values_list("artist", flat=True)), [ajeno.pk])


class DeteccionT8T9Tests(APITestCase):
    """La detección es la del servidor en `refresh`, como en las demás tareas, con el mismo S/A/N."""

    def setUp(self):
        self.perfil = ArtistProfileFactory()
        self.usuario = self.perfil.user
        self.sesion = PilotGuide.create(profile="Creador", client="App Android", created_by=None)
        PilotResponse.objects.create(session=self.sesion, consented_at=timezone.now())
        PilotGuide.link(self.sesion, self.usuario)
        PilotTask.objects.filter(session=self.sesion).exclude(task__in=("T8", "T9")).update(
            started_at=hace(900), finished_at=hace(800)
        )
        self.url = f"/api/v1/pilot/{self.sesion.join_code}/"

    def estado(self, tarea_id):
        datos = self.client.get(self.url).data
        return datos, next(t for t in datos["tasks"] if t["id"] == tarea_id)

    def test_t8_y_t9_se_detectan_solas_y_cierran_la_sesion(self):
        self.client.post(f"{self.url}start/")
        datos, t8 = self.estado("T8")
        self.assertEqual((datos["current"], t8["block"], t8["status"]), ("T8", "Datos de la cuenta", "en_curso"))

        self.usuario.refresh_from_db()
        self.usuario.instagram_url = "https://www.instagram.com/participante"
        self.usuario.save()
        self.assertEqual(self.estado("T8")[1]["status"], "en_curso")  # sin publicar todavía
        self.usuario.show_public_contact = True
        self.usuario.save()
        datos, t8 = self.estado("T8")
        self.assertEqual((t8["status"], t8["result"]), ("terminada", "S"))
        self.assertEqual(datos["current"], "T9")

        self.client.post(f"{self.url}start/")
        self.client.post(f"{self.url}help/")
        PayoutAccount.objects.create(artist=self.perfil, **DATOS_PAGO_PRUEBA)
        datos, t9 = self.estado("T9")
        self.assertEqual((t9["status"], t9["result"], t9["helps"]), ("terminada", "A", 1))
        self.assertIsNotNone(datos["finished_at"])
