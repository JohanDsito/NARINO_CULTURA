"""DIVIPOLA del DANE (V-0037): el archivo del repo, los nombres propios, la API para los selectores y el comando que
lo actualiza."""
import json
from io import StringIO
from pathlib import Path
from tempfile import TemporaryDirectory
from unittest.mock import MagicMock, patch

import requests
from django.core.management import CommandError, call_command
from django.test import SimpleTestCase, TestCase
from rest_framework.test import APIClient

from apps.shipping import divipola

URL = "/api/v1/shipping/divipola/"


class ArchivoDivipolaTests(SimpleTestCase):
    def test_trae_los_33_departamentos_y_los_64_municipios_de_narino(self):
        datos = divipola.datos()
        self.assertEqual(len(datos["departamentos"]), 33)
        narino = next(d for d in datos["departamentos"] if d["codigo"] == "52")
        self.assertEqual(narino["nombre"], "Nariño")
        self.assertEqual(len(narino["municipios"]), 64)
        self.assertIn("DANE", datos["fuente"])
        self.assertIn("Creative Commons", datos["licencia"])

    def test_busca_un_municipio_por_su_codigo(self):
        tumaco = divipola.municipio("52835")
        self.assertEqual(tumaco.nombre, "San Andrés de Tumaco")
        self.assertEqual(tumaco.departamento_codigo, "52")
        self.assertEqual(tumaco.departamento_nombre, "Nariño")
        self.assertIsNone(divipola.municipio("99999"))

    def test_los_nombres_quedan_como_nombres_propios(self):
        self.assertEqual(divipola.nombre_propio("SAN ANDRÉS DE TUMACO"), "San Andrés de Tumaco")
        self.assertEqual(divipola.nombre_propio("BOGOTÁ, D.C."), "Bogotá, D.C.")
        self.assertEqual(divipola.nombre_propio("EL CARMEN DE VIBORAL"), "El Carmen de Viboral")
        self.assertEqual(divipola.nombre_propio("VALLE DEL CAUCA"), "Valle del Cauca")
        self.assertEqual(divipola.nombre_propio("SANTA ROSA DE CABAL-RISARALDA"), "Santa Rosa de Cabal-Risaralda")


class DivipolaAPITests(TestCase):
    def test_sin_sesion_devuelve_los_departamentos_y_municipios_ordenados_por_nombre(self):
        res = APIClient().get(URL)
        self.assertEqual(res.status_code, 200)
        self.assertIn("public", res["Cache-Control"])
        nombres = [d["name"] for d in res.data["departments"]]
        self.assertEqual(nombres, sorted(nombres))
        narino = next(d for d in res.data["departments"] if d["code"] == "52")
        municipios = [m["name"] for m in narino["municipalities"]]
        self.assertEqual(municipios, sorted(municipios))
        self.assertIn({"code": "52001", "name": "Pasto"}, narino["municipalities"])
        self.assertEqual(res.data["updated"], divipola.datos()["actualizado"])
        self.assertIn("DANE", res.data["source"])


def _respuesta(cuerpo):
    res = MagicMock()
    res.json.return_value = cuerpo
    res.raise_for_status.return_value = None
    return res


META = {
    "name": "DIVIPOLA- Códigos municipios",
    "attribution": "Departamento Administrativo Nacional de Estadística - DANE",
    "license": {"name": "Creative Commons Attribution | Share Alike 4.0 International"},
    "rowsUpdatedAt": 1737751472,
}
FILAS = [
    {"cod_dpto": "52", "dpto": "NARIÑO", "cod_mpio": "52019", "nom_mpio": "ALBÁN"},
    {"cod_dpto": "52", "dpto": "NARIÑO", "cod_mpio": "52001", "nom_mpio": "PASTO"},
    {"cod_dpto": "11", "dpto": "BOGOTÁ, D.C.", "cod_mpio": "11001", "nom_mpio": "BOGOTÁ, D.C."},
]


class ActualizarDivipolaTests(SimpleTestCase):
    def setUp(self):
        self.tmp = TemporaryDirectory()
        self.addCleanup(self.tmp.cleanup)
        self.archivo = Path(self.tmp.name) / "divipola.json"
        parche = patch.object(divipola, "DATA_FILE", self.archivo)
        parche.start()
        self.addCleanup(parche.stop)
        self.addCleanup(divipola.datos.cache_clear)
        self.addCleanup(divipola._municipios.cache_clear)

    @patch("apps.shipping.management.commands.actualizar_divipola.requests.get")
    def test_regenera_el_archivo_con_su_fuente_fecha_y_licencia(self, get):
        get.side_effect = [_respuesta(META), _respuesta(FILAS)]
        salida = StringIO()
        call_command("actualizar_divipola", stdout=salida)
        datos = json.loads(self.archivo.read_text(encoding="utf-8"))
        self.assertEqual(datos["actualizado"], "2025-01-24")
        self.assertEqual(datos["licencia"], "Creative Commons Attribution | Share Alike 4.0 International")
        self.assertEqual(
            datos["fuente"],
            "Departamento Administrativo Nacional de Estadística - DANE, «DIVIPOLA- Códigos municipios», "
            "datos.gov.co (gdxc-w37w)",
        )
        self.assertEqual(
            datos["departamentos"],
            [
                {"codigo": "11", "nombre": "Bogotá, D.C.", "municipios": [{"codigo": "11001", "nombre": "Bogotá, D.C."}]},
                {
                    "codigo": "52",
                    "nombre": "Nariño",
                    "municipios": [{"codigo": "52001", "nombre": "Pasto"}, {"codigo": "52019", "nombre": "Albán"}],
                },
            ],
        )
        self.assertEqual(divipola.municipio("52019").nombre, "Albán")
        self.assertIn("2 departamentos y 3 municipios", salida.getvalue())

    @patch("apps.shipping.management.commands.actualizar_divipola.requests.get")
    def test_sin_conexion_no_toca_el_archivo(self, get):
        get.side_effect = requests.ConnectionError("sin red")
        with self.assertRaisesMessage(CommandError, "No se pudo descargar la DIVIPOLA: sin red"):
            call_command("actualizar_divipola", stdout=StringIO())
        self.assertFalse(self.archivo.exists())

    @patch("apps.shipping.management.commands.actualizar_divipola.requests.get")
    def test_una_respuesta_vacia_no_borra_el_archivo(self, get):
        get.side_effect = [_respuesta(META), _respuesta([])]
        with self.assertRaisesMessage(CommandError, "La DIVIPOLA llegó vacía"):
            call_command("actualizar_divipola", stdout=StringIO())
        self.assertFalse(self.archivo.exists())
