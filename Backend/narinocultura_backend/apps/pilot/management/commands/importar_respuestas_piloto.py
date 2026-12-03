"""
Carga en la plataforma las respuestas que ya estaban en la hoja de Google del piloto (#515), para no perderlas al
retirar el Google Form.

Recibe el CSV de la hoja «Encuestas» (Archivo → Descargar → CSV), con sus columnas «Código», «Recibida» y «Encuesta
(JSON)». Cada fila va a la sesión con ese código (P01…). El consentimiento de esas personas se firmó en papel, así que
no hay firma en la plataforma. Las filas sin sesión o con respuestas ya guardadas se informan y no se tocan.

Uso: python manage.py importar_respuestas_piloto encuestas.csv
"""
import csv
import json

from django.core.management.base import BaseCommand, CommandError
from django.db import transaction
from django.utils import timezone

from apps.pilot.models import PilotResponse, PilotSession
from services.pilot_response_service import COMPARATIVA, _minutos

TEXTOS = (
    ("municipality", "municipio", 80),
    ("useful_why", "utilPorque", 2000),
    ("would_use_why", "usariaPorque", 2000),
    ("most_useful", "masUtil", 2000),
    ("hardest", "masDificil", 2000),
    ("comments", "comentarios", 2000),
)


def _sus(valores):
    if not isinstance(valores, list):
        return []
    return [v if v in (1, 2, 3, 4, 5) else None for v in valores[:10]]


class Command(BaseCommand):
    help = "Carga las respuestas del Google Form del piloto (CSV de la hoja «Encuestas») en la plataforma."

    def add_arguments(self, parser):
        parser.add_argument("csv", help="CSV de la hoja «Encuestas».")

    def handle(self, *args, **options):
        try:
            with open(options["csv"], encoding="utf-8-sig", newline="") as archivo:
                filas = list(csv.DictReader(archivo))
        except OSError as exc:
            raise CommandError(f"No se pudo leer {options['csv']}: {exc.strerror}.") from exc
        if filas and not {"Código", "Encuesta (JSON)"} <= set(filas[0]):
            raise CommandError("El CSV no es el de la hoja «Encuestas»: faltan las columnas «Código» o «Encuesta (JSON)».")

        importadas, sin_sesion, ya_estaban, ilegibles = [], [], [], []
        for fila in filas:
            codigo = (fila.get("Código") or "").strip().upper()
            try:
                encuesta = json.loads(fila.get("Encuesta (JSON)") or "")
            except json.JSONDecodeError:
                ilegibles.append(codigo or "(sin código)")
                continue
            if not isinstance(encuesta, dict):
                ilegibles.append(codigo or "(sin código)")
                continue
            sesion = PilotSession.objects.filter(code=codigo).first()
            if sesion is None:
                sin_sesion.append(codigo or "(sin código)")
                continue
            if self._guardar(sesion, encuesta):
                importadas.append(codigo)
            else:
                ya_estaban.append(codigo)

        self.stdout.write(f"Importadas: {len(importadas)} ({', '.join(importadas) or '—'}).")
        for titulo, codigos in (
            ("Sin sesión en la plataforma", sin_sesion),
            ("Ya tenían respuestas (no se tocaron)", ya_estaban),
            ("Con la encuesta ilegible", ilegibles),
        ):
            if codigos:
                self.stdout.write(f"{titulo}: {', '.join(codigos)}.")

    @staticmethod
    @transaction.atomic
    def _guardar(sesion, encuesta) -> bool:
        respuesta, _ = PilotResponse.objects.select_for_update().get_or_create(session=sesion)
        if respuesta.answered_at is not None:
            return False
        ahora = timezone.now()
        respuesta.consented_at = respuesta.consented_at or ahora
        respuesta.full_name = str(encuesta.get("nombre") or "").strip()[:150]
        respuesta.document = str(encuesta.get("documento") or "").strip()[:30]
        respuesta.name_in_document = {"Sí": True, "No": False}.get(encuesta.get("nombreEnDocumento"))
        respuesta.photos = str(encuesta.get("fotos") or "").strip()[:40]
        respuesta.app_usage = str(encuesta.get("usoApps") or "").strip()[:10]
        for campo, clave, maximo in TEXTOS:
            setattr(respuesta, campo, str(encuesta.get(clave) or "").strip()[:maximo])
        for campo, clave, _ in COMPARATIVA:
            setattr(respuesta, campo, _minutos(encuesta, clave, {}))
        respuesta.sus = _sus(encuesta.get("sus"))
        respuesta.useful = encuesta.get("util") if encuesta.get("util") in PilotResponse.Choice.values else ""
        respuesta.would_use = encuesta.get("usaria") if encuesta.get("usaria") in PilotResponse.Choice.values else ""
        respuesta.answered_at = ahora
        respuesta.save()
        return True
