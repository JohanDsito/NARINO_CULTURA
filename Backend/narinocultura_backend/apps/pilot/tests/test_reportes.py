"""#515: el QR, el PDF de cada participante y el .xlsx de resultados salen de la plataforma, sin Google."""

import io
from datetime import timedelta

from django.test import override_settings
from django.utils import timezone
from openpyxl import load_workbook
from rest_framework.test import APITestCase

from apps.pilot.models import PilotIncident, PilotResponse, PilotSession, PilotTask
from apps.pilot.tests.test_plataforma import SUS_OK, png
from services.pilot_guide_service import PilotGuide
from services.pilot_report_service import _latin
from tests.factories import AdminUserFactory, UserFactory

SESIONES = "/api/v1/admin/pilot/sessions/"


def hace(segundos):
    return timezone.now() - timedelta(seconds=segundos)


def texto(pdf: bytes) -> str:
    # El PDF va sin comprimir; en sus cadenas los paréntesis van escapados
    return pdf.decode("latin-1").replace("\\(", "(").replace("\\)", ")")


class EnlaceYQrTests(APITestCase):
    @override_settings(FRONTEND_URL="https://narinocultura.uk/")
    def test_el_detalle_trae_el_enlace_y_su_qr_y_la_lista_no(self):
        self.client.force_authenticate(AdminUserFactory())
        creada = self.client.post(SESIONES, {"profile": "Gestor"}).data
        sesion = PilotSession.objects.get()
        self.assertEqual(creada["link_url"], f"https://narinocultura.uk/piloto/{sesion.link_token}")
        self.assertTrue(creada["qr_data_uri"].startswith("data:image/svg+xml;charset=utf-8,%3Csvg%20xmlns"))
        self.assertEqual(self.client.get(f"{SESIONES}{sesion.id}/").data["link_url"], creada["link_url"])
        self.assertNotIn("qr_data_uri", self.client.get(SESIONES).data[0])


class PdfTests(APITestCase):
    def setUp(self):
        self.admin = AdminUserFactory(first_name="Valery", last_name="Rosero")
        self.client.force_authenticate(self.admin)
        self.sesion = PilotGuide.create(profile="Comprador", client="Web", created_by=self.admin)

    def pdf(self, sesion=None):
        r = self.client.get(f"{SESIONES}{(sesion or self.sesion).id}/pdf/")
        self.assertEqual(r.status_code, 200)
        self.assertEqual(r["Content-Type"], "application/pdf")
        self.assertEqual(r["Cache-Control"], "no-store")
        self.assertTrue(r.content.startswith(b"%PDF"))
        return r, texto(r.content)

    def test_sin_consentimiento_ni_cuestionario_lo_dice(self):
        r, contenido = self.pdf()
        self.assertEqual(r["Content-Disposition"], 'attachment; filename="piloto-P01.pdf"')
        self.assertIn("Formato del participante P01", contenido)
        self.assertIn("Observador: Valery Rosero", contenido)
        self.assertIn("todavía no firma el consentimiento", contenido)
        self.assertIn("todavía no responde el cuestionario", contenido)
        self.assertIn("Ninguno.", contenido)

    def test_completo_lleva_firma_tareas_cuestionario_e_incidentes(self):
        tareas = PilotTask.objects.filter(session=self.sesion)
        tareas.update(started_at=hace(600), finished_at=hace(500))
        PilotTask.objects.filter(session=self.sesion, task="T5").update(note="Dudó con el carrito.", helps=1)
        PilotSession.objects.filter(pk=self.sesion.pk).update(started_at=hace(600), finished_at=hace(500))
        PilotResponse.objects.create(
            session=self.sesion, consented_at=hace(700), full_name="Ana Pérez", document="1085123456",
            name_in_document=True, photos="No autorizo fotos", signature=png(), answered_at=hace(100),
            municipality="Pasto", app_usage="Medio", minutes_musician=None, sus=SUS_OK, useful="Sí",
            comments="Muy bien — gracias…",
        )
        PilotIncident.objects.create(session=self.sesion, task="T5", module="Carrito", what="No vio pagar.", severity=2)
        contenido = self.pdf()[1]
        for esperado in (
            "Ana Pérez", "1085123456", "No autorizo fotos", "Firma", "/Subtype /Image",
            "Resultado de cada tarea", "Comprar una obra: carrito y pago",
            "Dudó con el carrito.", "Municipio donde vive", "Pasto", "No lo hace",
            "Puntaje SUS: 85 (Aceptable).", "Muy bien - gracias...", "No vio pagar.",
        ):
            self.assertIn(esperado, contenido, esperado)

    def test_con_los_datos_personales_borrados_no_los_lleva(self):
        PilotResponse.objects.create(
            session=self.sesion, consented_at=hace(700), full_name="Ana Pérez", document="1085123456",
            personal_data_erased_at=hace(10),
        )
        contenido = self.pdf()[1]
        self.assertNotIn("Ana Pérez", contenido)
        self.assertIn("se borraron el", contenido)
        self.assertNotIn("/Subtype /Image", contenido)

    def test_una_sesion_anterior_trae_el_observador_que_se_escribio(self):
        antigua = PilotSession.objects.create(code="P40", profile="Gestor", observer="Johan")
        PilotTask.objects.create(session=antigua, task="T1")
        contenido = self.pdf(antigua)[1]
        self.assertIn("sin terminar", contenido)
        self.assertIn("Observador: Johan", contenido)

    def test_solo_un_administrador(self):
        self.client.force_authenticate(UserFactory())
        self.assertEqual(self.client.get(f"{SESIONES}{self.sesion.id}/pdf/").status_code, 403)
        self.assertEqual(self.client.get("/api/v1/admin/pilot/results/").status_code, 403)

    def test_lo_que_no_cabe_en_la_fuente_se_reemplaza(self):
        self.assertEqual(_latin("«Sí» … — ✓"), "«Sí» ... - ?")
        self.assertEqual(_latin(None), "")


class ResultadosXlsxTests(APITestCase):
    def setUp(self):
        self.client.force_authenticate(AdminUserFactory())

    def libro(self):
        r = self.client.get("/api/v1/admin/pilot/results/")
        self.assertEqual(r.status_code, 200)
        self.assertEqual(r["Content-Disposition"], 'attachment; filename="resultados-piloto.xlsx"')
        return load_workbook(io.BytesIO(r.content))

    def test_llena_la_plantilla_con_codigos_y_sin_nombres(self):
        creador = PilotGuide.create(profile="Más de uno", client="App Android", created_by=None)
        PilotTask.objects.filter(session=creador).update(started_at=hace(600), finished_at=hace(500))
        PilotTask.objects.filter(session=creador, task="T3").update(detail="«Volcán» enviada; usó la mejora con IA.")
        PilotTask.objects.filter(session=creador, task="T5").update(detail="Orden ABC pagada con CARD.")
        PilotTask.objects.filter(session=creador, task="T6").update(finished_at=None, gave_up_at=hace(450), helps=3)
        PilotSession.objects.filter(pk=creador.pk).update(started_at=hace(600))
        PilotResponse.objects.create(
            session=creador, consented_at=hace(700), full_name="Ana Pérez", document="1085123456",
            photos="Autorizo fotos sin mi cara", answered_at=hace(10), municipality="Pasto", app_usage="Mucho",
            minutes_artwork=30, minutes_sale=12.5, sus=SUS_OK, useful="Sí", would_use="Tal vez", comments="Bien.",
        )
        PilotIncident.objects.create(session=creador, task="T6", module="Subastas", what="No entendió.", severity=3)
        PilotIncident.objects.create(session=creador, what="Se cayó el wifi.", severity=1)

        comprador = PilotGuide.create(profile="Comprador", client="Web", created_by=None)
        PilotTask.objects.filter(session=comprador, task="T5").update(
            started_at=hace(300), finished_at=hace(250), detail="Orden XYZ creada, en estado Pendiente."
        )
        gestor = PilotGuide.create(profile="Gestor", client="Web", created_by=None)
        PilotTask.objects.filter(session=gestor, task="T7").update(started_at=hace(300))

        libro = self.libro()

        registro = libro["Registro"]
        self.assertIsNone(registro["A5"].value)  # las filas de ejemplo se vacían
        fila = [c.value for c in registro[7]]
        self.assertEqual(fila[:5], ["P01", fila[1], "Más de uno", "Pasto", "Mucho"])
        self.assertEqual(fila[5:9], ["S", 100, 0, 0])
        self.assertEqual(fila[25:29], ["N", 120, 0, 3])  # T6
        self.assertEqual(fila[33:43], SUS_OK)
        self.assertEqual(fila[43:48], ["Sí", "Tal vez", None, None, "Bien."])
        self.assertNotIn("Ana Pérez", str([[c.value for c in r] for r in registro.iter_rows()]))
        # Comprador: lo que no es de su perfil queda vacío, y sin cuestionario no hay respuestas
        fila2 = [c.value for c in registro[8]]
        self.assertEqual(fila2[:5], ["P02", None, "Comprador", None, None])
        self.assertEqual(fila2[9:13], [None] * 4)

        comparativa = libro["Cliente y comparativa"]
        self.assertEqual(
            [c.value for c in comparativa[5]][1:10],
            ["App Android", 30.0, None, None, 12.5, "Pago de prueba", "Sí", "Sí", "Autorizo fotos sin mi cara"],
        )
        self.assertEqual(
            [c.value for c in comparativa[6]][1:10],
            ["Web", None, None, None, None, "Hasta la pantalla de pago, sin pagar", None, None, None],
        )
        self.assertEqual([c.value for c in comparativa[7]][7:9], [None, "No"])  # gestor: T3 no aplica, T7 sin hacer

        incidentes = libro["Incidentes"]
        self.assertIsNone(incidentes["A5"].value)
        self.assertEqual([c.value for c in incidentes[6]][:5], ["P01", "T6", "Subastas", "No entendió.", 3])
        self.assertEqual([c.value for c in incidentes[7]][:5], ["P01", None, None, "Se cayó el wifi.", 1])
        # Las fórmulas del resumen siguen ahí: las calcula Excel al abrirlo
        self.assertTrue(str(libro["Resumen"]["B7"].value).startswith("=IF("))

    def test_lo_que_se_escribe_va_como_texto_aunque_empiece_con_igual(self):
        sesion = PilotGuide.create(profile="Comprador", client="Web", created_by=None)
        PilotResponse.objects.create(
            session=sesion, consented_at=hace(700), answered_at=hace(10), municipality='=HYPERLINK("http://x.co","y")',
            app_usage="Poco", sus=SUS_OK, useful="No", would_use="No", comments="=1+1",
        )
        PilotIncident.objects.create(session=sesion, module="=A1", what="=2*3", severity=2)
        libro = self.libro()
        registro, incidentes = libro["Registro"], libro["Incidentes"]
        for celda, texto in (
            (registro["D7"], '=HYPERLINK("http://x.co","y")'),
            (registro["AV7"], "=1+1"),
            (incidentes["C6"], "=A1"),
            (incidentes["D6"], "=2*3"),
        ):
            self.assertEqual((celda.value, celda.data_type), (texto, "s"), celda.coordinate)

    def test_sin_sesiones_sale_la_plantilla_vacia(self):
        libro = self.libro()
        self.assertIsNone(libro["Registro"]["B7"].value)
        self.assertEqual(libro["Registro"]["A7"].value, "P01")
