import json
import os
from io import StringIO
from unittest.mock import patch

from django.core.management import call_command
from django.core.management.base import CommandError
from django.test import TestCase

from apps.artworks.models import Artwork
from apps.pilot.models import PilotSession
from apps.users.models import User
from services import datos_para_vender
from services.pilot_guide_service import PilotGuide


def escenario(ambiente="config.settings.e2e"):
    out = StringIO()
    with patch.dict(os.environ, {"DJANGO_SETTINGS_MODULE": ambiente}):
        call_command("e2e_compra_de_prueba", "--clave", "Clave-e2e-1", stdout=out)
    return json.loads(out.getvalue())


class CompraDePruebaTests(TestCase):
    """V-0037, I: el comando de las pruebas e2e deja una sesión del piloto en la web con la T5 en curso."""

    def test_la_t5_en_curso_con_su_obra_de_prueba(self):
        datos = escenario()
        sesion = PilotSession.objects.get(join_code=datos["codigo"])
        participante = User.objects.get(email=datos["participante"])
        obra = Artwork.objects.get(id=datos["obra"]["id"])

        self.assertEqual((sesion.client, sesion.participant, sesion.artwork), (PilotSession.Client.WEB, participante, obra))
        self.assertTrue(participante.check_password("Clave-e2e-1"))
        self.assertTrue(participante.is_verified)
        self.assertEqual((obra.title, obra.is_pilot_test, obra.status), (datos["obra"]["title"], True, "DISPONIBLE"))
        self.assertTrue(PilotGuide.consented(sesion))
        estados = {t.task: PilotGuide._status(t) for t in sesion.tasks.all()}
        self.assertEqual(estados, {"T1": "terminada", "T4": "terminada", "T5": "en_curso", "T6": "pendiente"})
        # La artista no tiene cuenta para recibir pagos ni datos de envío: para una obra de prueba no los necesita
        self.assertEqual(datos_para_vender.faltantes(obra.artist, de_prueba=True), ())

    def test_se_niega_fuera_de_los_ambientes_de_prueba(self):
        with self.assertRaises(CommandError):
            escenario(ambiente="config.settings.production")
        self.assertFalse(PilotSession.objects.exists())
