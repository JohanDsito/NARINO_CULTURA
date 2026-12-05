"""Departamentos y municipios de Colombia según la DIVIPOLA del DANE (V-0037).

El archivo `data/divipola.json` se genera con `manage.py actualizar_divipola`; su fuente, fecha y licencia están en
`docs/DIVIPOLA.md`. Se carga una sola vez por proceso."""
from __future__ import annotations

import json
from dataclasses import dataclass
from functools import cache
from pathlib import Path

DATA_FILE = Path(__file__).resolve().parent / "data" / "divipola.json"

# Las palabras que van en minúscula dentro de un nombre propio: «San Andrés de Tumaco», «El Carmen de Viboral»
_MINUSCULAS = {"de", "del", "la", "las", "los", "el", "y", "e", "en"}


@dataclass(frozen=True)
class Municipio:
    codigo: str
    nombre: str
    departamento_codigo: str
    departamento_nombre: str


def nombre_propio(texto: str) -> str:
    """«SAN ANDRÉS DE TUMACO» → «San Andrés de Tumaco»; «BOGOTÁ, D.C.» → «Bogotá, D.C.»."""
    palabras = []
    for i, palabra in enumerate(texto.split()):
        if "." in palabra:
            palabras.append(palabra.upper())
        elif i > 0 and palabra.lower() in _MINUSCULAS:
            palabras.append(palabra.lower())
        else:
            palabras.append("-".join(parte[:1].upper() + parte[1:].lower() for parte in palabra.split("-")))
    return " ".join(palabras)


@cache
def datos() -> dict:
    return json.loads(DATA_FILE.read_text(encoding="utf-8"))


@cache
def _municipios() -> dict[str, Municipio]:
    return {
        m["codigo"]: Municipio(m["codigo"], m["nombre"], d["codigo"], d["nombre"])
        for d in datos()["departamentos"]
        for m in d["municipios"]
    }


def municipio(codigo: str) -> Municipio | None:
    return _municipios().get(codigo)
