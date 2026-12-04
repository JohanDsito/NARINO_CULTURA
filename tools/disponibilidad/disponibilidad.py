"""Disponibilidad de producción a partir de las corridas del workflow «Disponibilidad de producción» (RNF12).

Cada corrida programada consulta /health/ de la API y la portada de la web: exitosa = en línea, fallida = caída.
Las corridas canceladas o en curso no cuentan. Usa la CLI `gh` (sin dependencias de Python).

    python tools/disponibilidad/disponibilidad.py [--repo JohanDsito/NARINO_CULTURA] [--json salida.json]
"""

import argparse
import json
import subprocess
import sys

WORKFLOW = "disponibilidad.yml"


def corridas(repo: str) -> list[dict]:
    salida = subprocess.run(
        ["gh", "run", "list", "-R", repo, "--workflow", WORKFLOW, "--limit", "5000",
         "--json", "conclusion,status,createdAt,event,databaseId"],
        check=True, capture_output=True, text=True, encoding="utf-8",
    ).stdout
    return json.loads(salida)


def resumen(lista: list[dict]) -> dict:
    terminadas = [c for c in lista if c["status"] == "completed" and c["conclusion"] in ("success", "failure")]
    exitosas = [c for c in terminadas if c["conclusion"] == "success"]
    fechas = sorted(c["createdAt"] for c in terminadas)
    return {
        "comprobaciones": len(terminadas),
        "exitosas": len(exitosas),
        "fallidas": len(terminadas) - len(exitosas),
        "disponibilidad_pct": round(100 * len(exitosas) / len(terminadas), 2) if terminadas else None,
        "desde": fechas[0] if fechas else None,
        "hasta": fechas[-1] if fechas else None,
        "fallas": sorted((c["createdAt"], c["databaseId"]) for c in terminadas if c["conclusion"] == "failure"),
        "sin_contar": len(lista) - len(terminadas),
    }


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--repo", default="JohanDsito/NARINO_CULTURA")
    parser.add_argument("--json", dest="salida")
    args = parser.parse_args()
    datos = resumen(corridas(args.repo))
    if args.salida:
        with open(args.salida, "w", encoding="utf-8") as f:
            json.dump(datos, f, ensure_ascii=False, indent=2)
    if not datos["comprobaciones"]:
        print("Todavía no hay corridas terminadas del monitor.")
        return 1
    print(f"Comprobaciones: {datos['comprobaciones']} ({datos['desde']} a {datos['hasta']})")
    print(f"Exitosas: {datos['exitosas']}  Fallidas: {datos['fallidas']}  Disponibilidad: {datos['disponibilidad_pct']} %")
    for fecha, run_id in datos["fallas"]:
        print(f"  caída: {fecha} (corrida {run_id})")
    return 0


if __name__ == "__main__":
    sys.exit(main())
