"""Disponibilidad de producción a partir de las corridas del workflow «Disponibilidad de producción» (RNF12).

Cada corrida sube el artefacto «comprobaciones» con una línea JSON por comprobación (tools/disponibilidad/comprobar.py,
cada 15 minutos): ok = en línea, si no = caída. Las corridas anteriores al 5 de diciembre de 2026 hacían una sola
comprobación y no tienen artefacto: cuentan por su resultado (exitosa = en línea, fallida = caída). Las corridas en curso
y las canceladas sin artefacto no cuentan. Usa la CLI `gh` (sin dependencias de Python).

    python tools/disponibilidad/disponibilidad.py [--repo JohanDsito/NARINO_CULTURA] [--json salida.json]
"""

import argparse
import json
import subprocess
import sys
import tempfile
from pathlib import Path

WORKFLOW = "disponibilidad.yml"
ARTEFACTO = "comprobaciones"


def gh(*args: str, check: bool = True) -> subprocess.CompletedProcess:
    return subprocess.run(["gh", *args], check=check, capture_output=True, text=True, encoding="utf-8")


def corridas(repo: str) -> list[dict]:
    salida = gh("run", "list", "-R", repo, "--workflow", WORKFLOW, "--limit", "5000",
                "--json", "conclusion,status,createdAt,event,databaseId").stdout
    return json.loads(salida)


def comprobaciones_de(repo: str, corrida: dict) -> list[dict] | None:
    """Las comprobaciones del artefacto de la corrida, o None si no lo tiene."""
    with tempfile.TemporaryDirectory() as carpeta:
        r = gh("run", "download", str(corrida["databaseId"]), "-R", repo, "-n", ARTEFACTO, "-D", carpeta, check=False)
        archivo = Path(carpeta) / "comprobaciones.jsonl"
        if r.returncode != 0 or not archivo.exists():
            return None
        lineas = archivo.read_text(encoding="utf-8").splitlines()
    return [json.loads(linea) for linea in lineas if linea.strip()]


def todas_las_comprobaciones(repo: str, lista: list[dict]) -> tuple[list[dict], int]:
    """Comprobaciones de todas las corridas terminadas y cuántas corridas no cuentan."""
    resultado, sin_contar = [], 0
    for corrida in lista:
        if corrida["status"] != "completed":
            sin_contar += 1
            continue
        del_artefacto = comprobaciones_de(repo, corrida)
        if del_artefacto is not None:
            resultado += [{**c, "corrida": corrida["databaseId"]} for c in del_artefacto]
        elif corrida["conclusion"] in ("success", "failure"):  # corrida antigua: una comprobación por corrida
            resultado.append({"hora": corrida["createdAt"], "ok": corrida["conclusion"] == "success",
                              "corrida": corrida["databaseId"]})
        else:
            sin_contar += 1
    return resultado, sin_contar


def resumen(comprobaciones: list[dict], sin_contar: int = 0) -> dict:
    exitosas = [c for c in comprobaciones if c["ok"]]
    fechas = sorted(c["hora"] for c in comprobaciones)
    return {
        "comprobaciones": len(comprobaciones),
        "exitosas": len(exitosas),
        "fallidas": len(comprobaciones) - len(exitosas),
        "disponibilidad_pct": round(100 * len(exitosas) / len(comprobaciones), 2) if comprobaciones else None,
        "desde": fechas[0] if fechas else None,
        "hasta": fechas[-1] if fechas else None,
        "fallas": sorted((c["hora"], c["corrida"]) for c in comprobaciones if not c["ok"]),
        "corridas_sin_contar": sin_contar,
    }


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--repo", default="JohanDsito/NARINO_CULTURA")
    parser.add_argument("--json", dest="salida")
    args = parser.parse_args()
    datos = resumen(*todas_las_comprobaciones(args.repo, corridas(args.repo)))
    if args.salida:
        with open(args.salida, "w", encoding="utf-8") as f:
            json.dump(datos, f, ensure_ascii=False, indent=2)
    if not datos["comprobaciones"]:
        print("Todavía no hay comprobaciones terminadas del monitor.")
        return 1
    print(f"Comprobaciones: {datos['comprobaciones']} ({datos['desde']} a {datos['hasta']})")
    print(f"Exitosas: {datos['exitosas']}  Fallidas: {datos['fallidas']}  Disponibilidad: {datos['disponibilidad_pct']} %")
    for hora, run_id in datos["fallas"]:
        print(f"  caída: {hora} (corrida {run_id})")
    return 0


if __name__ == "__main__":
    sys.exit(main())
