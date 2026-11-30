"""Detector de código repetido, sin dependencias (solo la librería estándar de Python).

Uso:
    python herramientas/duplicados.py <carpeta> --ext .py [.ts .tsx .dart] [--min 6] [--excluir tests migrations ...]

Busca bloques de al menos --min líneas iguales en dos o más lugares, después de normalizar:
- quita la indentación y los espacios de los extremos;
- ignora las líneas vacías, los comentarios de línea, las importaciones y las líneas de un solo carácter;
- no normaliza los nombres de variables: encuentra copias literales, que son las que más cuesta mantener.

Imprime un resumen (líneas analizadas, líneas repetidas y %) y los bloques ordenados por tamaño.
"""

from __future__ import annotations

import argparse
import hashlib
import os
import re
import sys
from collections import defaultdict

COMENTARIO = re.compile(r"^(#|//|/\*|\*|\*/)")
IMPORTACION = re.compile(r"^(import |from \S+ import |export \* from|export \{.*\} from|part )")


def lineas_utiles(ruta: str) -> list[tuple[int, str]]:
    salida = []
    with open(ruta, encoding="utf-8", errors="ignore") as f:
        for numero, linea in enumerate(f, start=1):
            texto = linea.strip()
            if len(texto) <= 1 or COMENTARIO.match(texto) or IMPORTACION.match(texto):
                continue
            salida.append((numero, texto))
    return salida


def archivos(raiz: str, extensiones: tuple[str, ...], excluir: set[str]):
    for carpeta, subcarpetas, nombres in os.walk(raiz):
        subcarpetas[:] = [s for s in subcarpetas if s not in excluir and not s.startswith(".")]
        for nombre in nombres:
            if not nombre.endswith(extensiones):
                continue
            if any(parte in nombre for parte in (".test.", "_test.", ".g.dart", ".freezed.dart")):
                continue
            yield os.path.join(carpeta, nombre)


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.add_argument("raiz")
    parser.add_argument("--ext", nargs="+", required=True)
    parser.add_argument("--min", type=int, default=6)
    parser.add_argument("--excluir", nargs="*", default=[])
    parser.add_argument("--top", type=int, default=40)
    args = parser.parse_args()

    excluir = {"node_modules", "coverage", "dist", "build", "__pycache__", "migrations", *args.excluir}
    contenido: dict[str, list[tuple[int, str]]] = {}
    ventanas: dict[str, list[tuple[str, int]]] = defaultdict(list)
    for ruta in archivos(args.raiz, tuple(args.ext), excluir):
        lineas = lineas_utiles(ruta)
        contenido[ruta] = lineas
        for i in range(len(lineas) - args.min + 1):
            bloque = "\n".join(t for _, t in lineas[i : i + args.min])
            ventanas[hashlib.sha1(bloque.encode()).hexdigest()].append((ruta, i))

    # Líneas que forman parte de algún bloque repetido (en cualquier lugar)
    repetidas: dict[str, set[int]] = defaultdict(set)
    grupos: dict[frozenset, int] = {}
    for apariciones in ventanas.values():
        if len(apariciones) < 2:
            continue
        for ruta, i in apariciones:
            repetidas[ruta].update(range(i, i + args.min))
        clave = frozenset((r, i) for r, i in apariciones)
        grupos[clave] = args.min

    total = sum(len(v) for v in contenido.values())
    dup = sum(len(v) for v in repetidas.values())
    print(f"archivos {len(contenido)} · líneas útiles {total} · repetidas {dup} · {100 * dup / max(total, 1):.2f} %")

    # Une ventanas consecutivas en bloques más largos para el informe
    bloques: dict[tuple, int] = {}
    for apariciones in ventanas.values():
        if len(apariciones) < 2:
            continue
        lugares = tuple(sorted(apariciones))
        base = tuple((r, i - 1) for r, i in lugares)
        if base in bloques:
            largo = bloques.pop(base) + 1
        else:
            largo = args.min
        bloques[lugares] = largo
    ordenados = sorted(bloques.items(), key=lambda kv: (-kv[1] * len(kv[0]), kv[0]))
    vistos: set = set()
    mostrados = 0
    for lugares, largo in ordenados:
        firma = tuple(r for r, _ in lugares)
        if (firma, largo) in vistos:
            continue
        vistos.add((firma, largo))
        partes = []
        for ruta, i in lugares:
            inicio = contenido[ruta][i - largo + args.min][0] if i - largo + args.min >= 0 else contenido[ruta][0][0]
            partes.append(f"{os.path.relpath(ruta, args.raiz)}:{inicio}")
        print(f"- {largo} líneas × {len(lugares)}: " + " | ".join(partes))
        mostrados += 1
        if mostrados >= args.top:
            break
    return 0


if __name__ == "__main__":
    sys.exit(main())
