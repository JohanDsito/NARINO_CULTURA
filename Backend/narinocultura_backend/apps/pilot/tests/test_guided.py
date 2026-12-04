"""Prueba piloto guiada: el participante sigue las tareas en la app y la plataforma detecta que las terminó (Tabla 38),
con las reglas del protocolo (7.1) para S, A y N."""

from datetime import timedelta

from django.utils import timezone
from django.utils.dateparse import parse_datetime
from rest_framework.test import APITestCase

from apps.artists.models import Follow
from apps.pilot.models import ALFABETO_INGRESO, PilotResponse, PilotSession, PilotTask
from services.pilot_guide_service import PilotGuide
from tests.factories import AdminUserFactory, ArtistProfileFactory, ArtworkFactory, UserFactory

SESIONES = "/api/v1/admin/pilot/sessions/"


def hace(segundos):
    return timezone.now() - timedelta(seconds=segundos)


class ConsolaTests(APITestCase):
    def setUp(self):
        self.admin = AdminUserFactory()
        self.client.force_authenticate(self.admin)
        # Quien compra (T5) lleva una obra de prueba del piloto: la consola la toma por defecto (V-0036)
        ArtworkFactory(is_pilot_test=True)

    def crear(self, **datos):
        return self.client.post(SESIONES, {"profile": "Creador", **datos})

    def test_solo_la_administracion_maneja_las_sesiones(self):
        self.client.force_authenticate(UserFactory())
        self.assertEqual(self.client.get(SESIONES).status_code, 403)
        self.assertEqual(self.crear().status_code, 403)

    def test_crea_la_sesion_con_su_codigo_de_ingreso_y_las_tareas_de_su_perfil(self):
        r = self.crear()
        self.assertEqual(r.status_code, 201, r.data)
        # #515: el código es el siguiente libre y el observador, quien crea la sesión, con su nombre completo
        nombre = f"{self.admin.first_name} {self.admin.last_name}".strip()
        self.assertEqual((r.data["code"], r.data["observer"], r.data["client"]), ("P01", nombre, "App Android"))
        self.assertEqual(len(r.data["join_code"]), 6)
        self.assertTrue(set(r.data["join_code"]) <= set(ALFABETO_INGRESO))
        self.assertEqual([t["id"] for t in r.data["tasks"]], ["T1", "T2", "T3", "T4", "T7"])
        self.assertEqual(r.data["current"], "T1")
        self.assertIsNone(r.data["participant_email"])
        self.assertEqual(PilotSession.objects.get().created_by, self.admin)

        comprador = self.crear(profile="Comprador", client="Web")
        self.assertEqual(comprador.data["code"], "P02")
        self.assertEqual([t["id"] for t in comprador.data["tasks"]], ["T1", "T4", "T5", "T6"])
        self.assertEqual(str(PilotSession.objects.get(code="P02")), "P02")
        self.assertEqual(str(PilotTask.objects.get(session__code="P02", task="T5")), "P02 T5")

    def test_rechaza_datos_que_no_son_del_formato(self):
        r = self.crear(profile="Otro", client="iPhone")
        self.assertEqual(r.status_code, 400)
        self.assertEqual(r.data["profile"], "Elige el perfil del participante.")
        self.assertEqual(r.data["client"], "Elige App Android o Web.")
        self.assertFalse(PilotSession.objects.exists())

    def test_lista_ve_y_borra_las_sesiones_con_el_correo_de_la_cuenta_enlazada(self):
        sesion = PilotGuide.create(code="P03", profile="Gestor", client="App Android", created_by=None)
        participante = UserFactory(email="p03@correo.co")
        PilotGuide.link(sesion, participante)

        lista = self.client.get(SESIONES).data
        self.assertEqual(
            [(s["code"], s["participant_email"], s["linked"]) for s in lista], [("P03", "p03@correo.co", True)]
        )
        detalle = self.client.get(f"{SESIONES}{sesion.id}/")
        self.assertEqual(detalle.data["id"], str(sesion.id))

        self.assertEqual(self.client.delete(f"{SESIONES}{sesion.id}/").status_code, 204)
        self.assertFalse(PilotTask.objects.exists())
        self.assertEqual(self.client.get(f"{SESIONES}{sesion.id}/").status_code, 404)

    def test_si_se_borra_la_cuenta_de_prueba_los_tiempos_se_quedan_con_el_codigo(self):
        sesion = PilotGuide.create(code="P04", profile="Creador", client="Web", created_by=None)
        participante = UserFactory()
        PilotGuide.link(sesion, participante)
        participante.delete()
        sesion.refresh_from_db()
        self.assertIsNone(sesion.participant)
        self.assertEqual(sesion.tasks.count(), 5)


class ParticipanteTests(APITestCase):
    def setUp(self):
        self.sesion = PilotGuide.create(code="P01", profile="Creador", client="App Android", created_by=None)
        # Sin consentimiento no arranca la T1 (#515): estas pruebas parten de él firmado
        PilotResponse.objects.create(session=self.sesion, consented_at=timezone.now())
        self.url = f"/api/v1/pilot/{self.sesion.join_code}/"
        self.usuario = UserFactory()

    def accion(self, nombre, esperado=200):
        r = self.client.post(f"{self.url}{nombre}/")
        self.assertEqual(r.status_code, esperado, getattr(r, "data", None))
        return r.data

    def tarea(self, datos, tarea_id):
        return next(t for t in datos["tasks"] if t["id"] == tarea_id)

    def iniciada_hace(self, tarea_id, segundos):
        PilotTask.objects.filter(session=self.sesion, task=tarea_id).update(started_at=hace(segundos))
        PilotSession.objects.filter(pk=self.sesion.pk).update(started_at=hace(segundos))

    def entro(self, segundos_atras):
        type(self.usuario).objects.filter(pk=self.usuario.pk).update(last_login=hace(segundos_atras))

    def enlazar(self):
        self.client.force_authenticate(self.usuario)
        self.accion("link")
        self.client.force_authenticate(None)

    def test_un_codigo_que_no_existe_o_vencido_no_sirve(self):
        r = self.client.get("/api/v1/pilot/ZZZZZZ/")
        self.assertEqual(r.status_code, 404)
        self.assertEqual(
            r.data["detail"], "El código de la prueba no es válido o ya venció. Pídele uno nuevo a quien te acompaña."
        )
        PilotSession.objects.filter(pk=self.sesion.pk).update(created_at=hace(13 * 3600))
        self.assertEqual(self.client.get(self.url).status_code, 404)

    def test_el_codigo_se_acepta_en_minusculas_y_muestra_la_instruccion(self):
        datos = self.client.get(f"/api/v1/pilot/{self.sesion.join_code.lower()}/").data
        t1 = self.tarea(datos, "T1")
        self.assertEqual(t1["instruction"], "Cree una cuenta nueva en la aplicación y entre con ella.")
        self.assertEqual((t1["status"], t1["max_seconds"], t1["result"], t1["seconds"]), ("pendiente", 240, "", None))
        self.assertNotIn("join_code", datos)
        self.assertLess(abs((parse_datetime(datos["now"]) - timezone.now()).total_seconds()), 5)
        self.assertFalse(datos["linked"])

    def test_empezar_arranca_la_tarea_que_sigue_una_sola_vez(self):
        datos = self.accion("start")
        self.assertEqual(self.tarea(datos, "T1")["status"], "en_curso")
        inicio = datos["started_at"]
        self.assertEqual(self.accion("start")["started_at"], inicio)

    def test_ayuda_y_no_pude_necesitan_una_tarea_en_curso(self):
        self.assertEqual(self.accion("help", 409)["detail"], "No hay una tarea en curso.")
        self.assertEqual(self.accion("give-up", 409)["detail"], "No hay una tarea en curso.")
        # Un error fuera de una tarea no se cuenta
        self.assertEqual(self.tarea(self.accion("error"), "T1")["errors"], 0)
        self.assertEqual(self.client.post(f"{self.url}bailar/").status_code, 404)

    def test_terminar_a_tiempo_sin_ayuda_es_s_con_su_tiempo_y_con_ayuda_es_a(self):
        self.enlazar()
        self.iniciada_hace("T1", 100)
        self.entro(10)
        datos = self.client.get(self.url).data
        t1 = self.tarea(datos, "T1")
        self.assertEqual((t1["status"], t1["result"], t1["seconds"]), ("terminada", "S", 90))
        self.assertEqual(t1["detail"], "Cuenta verificada y sesión iniciada.")
        self.assertEqual(datos["current"], "T2")

    def test_las_ayudas_y_los_errores_se_cuentan_y_con_una_ayuda_queda_a(self):
        self.accion("start")
        self.accion("help")
        datos = self.accion("error")
        self.assertEqual((self.tarea(datos, "T1")["helps"], self.tarea(datos, "T1")["errors"]), (1, 1))
        self.enlazar()
        self.entro(0)
        self.assertEqual(self.tarea(self.client.get(self.url).data, "T1")["result"], "A")

    def test_con_mas_de_dos_ayudas_la_tarea_queda_n_y_pasa_a_la_siguiente(self):
        self.accion("start")
        self.accion("help")
        self.accion("help")
        datos = self.accion("help")
        t1 = self.tarea(datos, "T1")
        self.assertEqual((t1["status"], t1["result"], t1["seconds"], t1["helps"]), ("no_pudo", "N", 240, 3))
        self.assertEqual(datos["current"], "T2")

    def test_no_pude_deja_la_tarea_n_con_el_tiempo_maximo(self):
        self.accion("start")
        datos = self.accion("give-up")
        self.assertEqual((self.tarea(datos, "T1")["result"], self.tarea(datos, "T1")["seconds"]), ("N", 240))

    def test_al_pasar_del_tiempo_maximo_queda_n_sola(self):
        self.iniciada_hace("T1", 241)
        datos = self.client.get(self.url).data
        t1 = PilotTask.objects.get(session=self.sesion, task="T1")
        self.assertEqual(self.tarea(datos, "T1")["result"], "N")
        self.assertEqual(t1.gave_up_at, t1.started_at + timedelta(seconds=240))

    def test_si_la_cumplio_despues_del_maximo_tambien_es_n(self):
        self.enlazar()
        self.iniciada_hace("T1", 300)
        self.entro(10)
        t1 = self.tarea(self.client.get(self.url).data, "T1")
        self.assertEqual((t1["status"], t1["result"], t1["seconds"]), ("terminada", "N", 240))

    def test_sin_cuenta_enlazada_o_con_un_ingreso_anterior_no_se_da_por_terminada(self):
        self.iniciada_hace("T1", 60)
        self.entro(0)
        self.assertEqual(self.client.get(self.url).data["current"], "T1")
        self.enlazar()
        self.entro(120)
        self.assertEqual(self.tarea(self.client.get(self.url).data, "T1")["status"], "en_curso")

    def test_la_t2_se_detecta_con_el_perfil_guardado_durante_la_tarea(self):
        self.enlazar()
        PilotTask.objects.filter(session=self.sesion, task="T1").update(started_at=hace(200), finished_at=hace(150))
        self.iniciada_hace("T2", 60)
        ArtistProfileFactory(user=self.usuario, artistic_name="Ana Barniz", bio="Talla en madera")
        t2 = self.tarea(self.client.get(self.url).data, "T2")
        self.assertEqual((t2["status"], t2["result"]), ("terminada", "S"))
        self.assertEqual(t2["detail"], "Perfil «Ana Barniz» guardado.")

    def test_la_t4_necesita_seguir_a_un_artista_y_la_busqueda_de_musicos(self):
        sesion = PilotGuide.create(code="P05", profile="Comprador", client="App Android", created_by=None)
        PilotResponse.objects.create(session=sesion, consented_at=timezone.now())
        url = f"/api/v1/pilot/{sesion.join_code}/"
        PilotGuide.link(sesion, self.usuario)
        PilotTask.objects.filter(session=sesion, task="T1").update(started_at=hace(300), finished_at=hace(250))
        PilotTask.objects.filter(session=sesion, task="T4").update(started_at=hace(60))

        # La búsqueda sola no basta: falta seguir a alguien
        self.client.post(f"{url}search/")
        self.assertEqual(self.tarea(self.client.get(url).data, "T4")["status"], "en_curso")
        primera = PilotTask.objects.get(session=sesion, task="T4").searched_at
        self.client.post(f"{url}search/")
        self.assertEqual(PilotTask.objects.get(session=sesion, task="T4").searched_at, primera)

        Follow.objects.create(follower=self.usuario, artist=ArtistProfileFactory(artistic_name="Luis"))
        t4 = self.tarea(self.client.get(url).data, "T4")
        self.assertEqual((t4["status"], t4["searched"]), ("terminada", True))

    def test_seguir_sin_buscar_no_termina_la_t4_y_buscar_en_otra_tarea_no_cuenta(self):
        sesion = PilotGuide.create(code="P06", profile="Comprador", client="App Android", created_by=None)
        PilotResponse.objects.create(session=sesion, consented_at=timezone.now())
        url = f"/api/v1/pilot/{sesion.join_code}/"
        PilotGuide.link(sesion, self.usuario)
        self.client.post(f"{url}start/")
        self.client.post(f"{url}search/")
        self.assertFalse(PilotTask.objects.get(session=sesion, task="T4").searched_at)

        PilotTask.objects.filter(session=sesion, task="T1").update(finished_at=timezone.now())
        PilotTask.objects.filter(session=sesion, task="T4").update(started_at=hace(30))
        Follow.objects.create(follower=self.usuario, artist=ArtistProfileFactory())
        self.assertEqual(self.tarea(self.client.get(url).data, "T4")["status"], "en_curso")

    def test_enlazar_pide_sesion_y_no_pasa_la_prueba_a_otra_cuenta(self):
        self.assertEqual(self.client.post(f"{self.url}link/").status_code, 401)
        self.enlazar()
        self.client.force_authenticate(self.usuario)
        self.assertTrue(self.accion("link")["linked"])
        self.client.force_authenticate(UserFactory())
        self.assertEqual(self.accion("link", 409)["detail"], "Esta prueba ya está enlazada a otra cuenta.")

    def test_al_terminar_todas_las_tareas_la_sesion_termina(self):
        PilotTask.objects.filter(session=self.sesion).exclude(task="T7").update(
            started_at=hace(500), finished_at=hace(400)
        )
        self.iniciada_hace("T7", 30)
        datos = self.accion("give-up")
        self.assertIsNone(datos["current"])
        self.assertIsNotNone(datos["finished_at"])
        self.assertEqual(self.accion("start", 409)["detail"], "La prueba ya terminó.")
        # Ya cerrada, no cambia
        self.assertEqual(self.client.get(self.url).data["finished_at"], datos["finished_at"])
