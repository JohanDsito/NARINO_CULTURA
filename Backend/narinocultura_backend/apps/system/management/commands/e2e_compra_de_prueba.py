"""
Escenario de las pruebas end-to-end de la compra de prueba del piloto (V-0037, I): una sesión del piloto en la web con
la T5 en curso y su obra de prueba.

Hace lo que en producción hacen el observador y el participante, por los mismos caminos del código: crea la sesión con
la obra (`PilotGuide.create`), la enlaza a una cuenta nueva (`PilotGuide.link`), firma el consentimiento, da por
terminadas las tareas anteriores a la T5 y empieza la T5 (`PilotGuide.start`). La artista también es nueva y no tiene
ni cuenta para recibir pagos ni datos de envío: para una obra de prueba no los necesita.

Como seed_demo, solo corre con config.settings.e2e o config.settings.development, nunca en Railway. Imprime un JSON con
el correo del participante, el código de ingreso de la sesión y la obra.

Uso: DJANGO_SETTINGS_MODULE=config.settings.e2e python manage.py e2e_compra_de_prueba --clave <clave>
"""
import json
from decimal import Decimal
from uuid import uuid4

from django.core.management.base import BaseCommand
from django.utils import timezone

from apps.artists.models import ArtistProfile
from apps.artworks.models import Artwork, Category
from apps.pilot.models import PilotResponse, PilotSession
from apps.system.management.commands.e2e_subasta_sin_pagar import Command as SubastaSinPagar
from apps.system.management.commands.seed_demo import exigir_ambiente_de_pruebas
from apps.users.models import User
from services.pilot_guide_service import PilotGuide

PRECIO = Decimal("250000")


class Command(BaseCommand):
    help = "Pruebas e2e: sesión del piloto con la T5 en curso y su obra de prueba (V-0037, I)."

    def add_arguments(self, parser):
        parser.add_argument("--clave", required=True, help="Contraseña de las cuentas nuevas.")

    def handle(self, *args, **options):
        exigir_ambiente_de_pruebas("e2e_compra_de_prueba")
        sufijo = uuid4().hex[:8]
        clave = options["clave"]
        artista = SubastaSinPagar._usuario(f"e2e-artista-{sufijo}@e2e.test", "Artista", User.Role.ARTISTA, clave)
        participante = SubastaSinPagar._usuario(
            f"e2e-piloto-{sufijo}@e2e.test", "Participante", User.Role.COMPRADOR, clave
        )
        perfil = ArtistProfile.objects.create(
            user=artista,
            slug=f"e2e-piloto-{sufijo}",
            artistic_name=f"Artista {sufijo}",
            discipline="Pintor",
            city="Pasto",
            is_public=True,
        )
        categoria, _ = Category.objects.get_or_create(slug="pintura", defaults={"name": "Pintura"})
        obra = Artwork.objects.create(
            artist=perfil,
            title=f"Obra de prueba {sufijo}",
            price=PRECIO,
            status=Artwork.Status.DISPONIBLE,
            category=categoria,
            description="Obra de prueba del piloto de las pruebas e2e.",
            is_pilot_test=True,
        )

        sesion = PilotGuide.create(profile="Comprador", client=PilotSession.Client.WEB, created_by=None, artwork=obra)
        PilotGuide.link(sesion, participante)
        ahora = timezone.now()
        PilotResponse.objects.create(session=sesion, consented_at=ahora)
        sesion.tasks.filter(task__lt="T5").update(started_at=ahora, finished_at=ahora)
        PilotGuide.start(sesion)

        self.stdout.write(json.dumps({
            "participante": participante.email,
            "codigo": sesion.join_code,
            "obra": {"id": str(obra.id), "title": obra.title},
        }))
