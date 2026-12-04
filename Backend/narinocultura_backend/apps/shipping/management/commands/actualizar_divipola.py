"""Regenera `apps/shipping/data/divipola.json` desde el conjunto «DIVIPOLA - Códigos municipios» del DANE, publicado
en datos.gov.co. Se corre a mano cuando el DANE publica cambios y el resultado se revisa en un PR."""
import json
from collections import defaultdict
from datetime import UTC, datetime

import requests
from django.core.management.base import BaseCommand, CommandError

from apps.shipping import divipola

CONJUNTO = "gdxc-w37w"
META_URL = f"https://www.datos.gov.co/api/views/{CONJUNTO}.json"
FILAS_URL = f"https://www.datos.gov.co/resource/{CONJUNTO}.json"


class Command(BaseCommand):
    help = "Descarga la DIVIPOLA del DANE y regenera apps/shipping/data/divipola.json"

    def handle(self, *args, **options):
        try:
            meta = requests.get(META_URL, timeout=30)
            meta.raise_for_status()
            filas = requests.get(
                FILAS_URL, params={"$limit": 5000, "$select": "cod_dpto,dpto,cod_mpio,nom_mpio"}, timeout=60
            )
            filas.raise_for_status()
        except requests.RequestException as e:
            raise CommandError(f"No se pudo descargar la DIVIPOLA: {e}") from e
        meta, filas = meta.json(), filas.json()
        if not filas:
            raise CommandError("La DIVIPOLA llegó vacía: no se cambia el archivo.")

        departamentos = {}
        municipios = defaultdict(list)
        for fila in filas:
            departamentos[fila["cod_dpto"]] = divipola.nombre_propio(fila["dpto"])
            municipios[fila["cod_dpto"]].append(
                {"codigo": fila["cod_mpio"], "nombre": divipola.nombre_propio(fila["nom_mpio"])}
            )
        actualizado = datetime.fromtimestamp(meta["rowsUpdatedAt"], tz=UTC).date().isoformat()
        contenido = {
            "fuente": f"{meta['attribution']}, «{meta['name']}», datos.gov.co ({CONJUNTO})",
            "licencia": meta["license"]["name"],
            "actualizado": actualizado,
            "departamentos": [
                {"codigo": codigo, "nombre": nombre, "municipios": sorted(municipios[codigo], key=lambda m: m["codigo"])}
                for codigo, nombre in sorted(departamentos.items())
            ],
        }
        divipola.DATA_FILE.write_text(json.dumps(contenido, ensure_ascii=False, indent=1) + "\n", encoding="utf-8")
        divipola.datos.cache_clear()
        divipola._municipios.cache_clear()
        self.stdout.write(
            self.style.SUCCESS(f"DIVIPOLA del {actualizado}: {len(departamentos)} departamentos y {len(filas)} municipios.")
        )
