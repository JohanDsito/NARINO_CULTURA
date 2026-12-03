"""#515: las respuestas que ya estaban en la hoja de Google se cargan en la plataforma por código."""

import csv
import json
import os
import tempfile
from io import StringIO

from django.core.management import call_command
from django.core.management.base import CommandError
from django.test import TestCase
from django.utils import timezone

from apps.pilot.models import PilotResponse
from services.pilot_guide_service import PilotGuide

ENCUESTA = {
    "codigo": "P01",
    "nombre": "Ana Pérez",
    "documento": "1085123456",
    "correo": "ana@correo.co",
    "nombreEnDocumento": "Sí",
    "fotos": "No autorizo fotos",
    "municipio": "Pasto",
    "usoApps": "Mucho",
    "minObra": "30",
    "minEvento": "",
    "minMusico": "no sé",
    "minVenta": "12,5",
    "sus": [4, 2, 5, 1, 4, 2, 5, 1, 4, 9],
    "util": "Sí",
    "utilPorque": "Me sirve.",
    "usaria": "Quizás",
    "comentarios": "Bien.",
}


class ImportarRespuestasTests(TestCase):
    def setUp(self):
        self.sesion = PilotGuide.create(profile="Creador", client="Web", created_by=None)
        carpeta = tempfile.mkdtemp()
        self.ruta = os.path.join(carpeta, "encuestas.csv")
        self.addCleanup(lambda: os.path.exists(self.ruta) and os.remove(self.ruta))

    def csv(self, filas, encabezados=("Código", "Recibida", "Encuesta (JSON)")):
        with open(self.ruta, "w", encoding="utf-8", newline="") as archivo:
            escritor = csv.writer(archivo)
            escritor.writerow(encabezados)
            escritor.writerows(filas)

    def importar(self):
        salida = StringIO()
        call_command("importar_respuestas_piloto", self.ruta, stdout=salida)
        return salida.getvalue()

    def test_carga_por_codigo_e_informa_lo_que_no_pudo(self):
        PilotResponse.objects.create(
            session=PilotGuide.create(profile="Gestor", client="Web", created_by=None), answered_at=timezone.now()
        )
        self.csv([
            ["p01", "3/12/2026 10:00:00", json.dumps(ENCUESTA)],
            ["P02", "3/12/2026 10:05:00", json.dumps({"municipio": "Ipiales"})],
            ["P07", "3/12/2026 10:10:00", json.dumps(ENCUESTA)],
            ["P08", "", "no es json"],
            ["", "", "[1, 2]"],
        ])
        salida = self.importar()
        self.assertIn("Importadas: 1 (P01).", salida)
        self.assertIn("Sin sesión en la plataforma: P07.", salida)
        self.assertIn("Ya tenían respuestas (no se tocaron): P02.", salida)
        self.assertIn("Con la encuesta ilegible: P08, (sin código).", salida)

        r = PilotResponse.objects.get(session=self.sesion)
        self.assertEqual((r.full_name, r.document, r.name_in_document), ("Ana Pérez", "1085123456", True))
        self.assertEqual((r.municipality, r.app_usage, r.photos), ("Pasto", "Mucho", "No autorizo fotos"))
        self.assertEqual(
            [r.minutes_artwork, r.minutes_event, r.minutes_musician, float(r.minutes_sale)], [30, None, None, 12.5]
        )
        self.assertEqual(r.sus, [4, 2, 5, 1, 4, 2, 5, 1, 4, None])
        self.assertEqual((r.useful, r.would_use, r.useful_why, r.comments), ("Sí", "", "Me sirve.", "Bien."))
        self.assertIsNotNone(r.consented_at)
        self.assertFalse(r.signature)

        # Repetir no duplica ni pisa
        self.assertIn("Ya tenían respuestas (no se tocaron): P01, P02.", self.importar())

    def test_datos_que_faltan_o_de_otro_tipo(self):
        self.csv([["P01", "", json.dumps({"sus": "4,2", "nombreEnDocumento": "Tal vez"})]])
        self.assertIn("Importadas: 1 (P01).", self.importar())
        r = PilotResponse.objects.get()
        self.assertEqual((r.sus, r.name_in_document, r.full_name), ([], None, ""))

    def test_sin_filas_no_importa_nada(self):
        self.csv([])
        self.assertIn("Importadas: 0 (—).", self.importar())

    def test_otro_csv_o_un_archivo_que_no_existe(self):
        self.csv([["P01", "x"]], encabezados=("Código", "Otra"))
        with self.assertRaisesMessage(CommandError, "no es el de la hoja «Encuestas»"):
            self.importar()
        with self.assertRaisesMessage(CommandError, "No se pudo leer"):
            call_command("importar_respuestas_piloto", "/no/existe.csv", stdout=StringIO())
