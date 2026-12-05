"""Comprobaciones de disponibilidad de producción para el workflow «Disponibilidad de producción» (RNF12).

Cada CADA_SEG segundos (15 minutos) consulta /health/ de la API (base de datos y caché en ok) y la portada de la web
(200 con el contenedor de React), durante VENTANA_MIN minutos. Cada comprobación queda como una línea JSON en
comprobaciones.jsonl, que el workflow sube como artefacto. Sin reintentos: una falla cuenta como caída, para no inflar
la cifra. Termina con 1 si alguna comprobación falló. Solo hace GET, sin secretos ni dependencias.

    API_HEALTH=... WEB=... VENTANA_MIN=330 CADA_SEG=900 python tools/disponibilidad/comprobar.py
"""

import json
import os
import sys
import time
import urllib.error
import urllib.request
from datetime import datetime, timezone

TIEMPO_MAX = 30  # segundos por consulta


def pedir(url: str) -> tuple[int, bytes]:
    peticion = urllib.request.Request(url, headers={"User-Agent": "narinocultura-disponibilidad"})
    try:
        with urllib.request.urlopen(peticion, timeout=TIEMPO_MAX) as respuesta:
            return respuesta.status, respuesta.read()
    except urllib.error.HTTPError as error:
        return error.code, b""


def revisar_api(url: str) -> tuple[bool, str]:
    try:
        codigo, cuerpo = pedir(url)
        if codigo != 200:
            return False, f"HTTP {codigo}"
        datos = json.loads(cuerpo)
        checks = datos.get("checks") or {}
        ok = datos.get("status") == "ok" and bool(checks) and all(v == "ok" for v in checks.values())
        return ok, json.dumps(checks)
    except Exception as error:  # red, tiempo agotado o JSON inválido: la API no está en línea
        return False, f"{type(error).__name__}: {error}"


def revisar_web(url: str) -> tuple[bool, str]:
    try:
        codigo, cuerpo = pedir(url)
        if codigo != 200:
            return False, f"HTTP {codigo}"
        return b'<div id="root">' in cuerpo, "HTTP 200"
    except Exception as error:
        return False, f"{type(error).__name__}: {error}"


def comprobar(api: str, web: str) -> dict:
    api_ok, api_detalle = revisar_api(api)
    web_ok, web_detalle = revisar_web(web)
    return {
        "hora": datetime.now(timezone.utc).isoformat(timespec="seconds").replace("+00:00", "Z"),
        "ok": api_ok and web_ok,
        "api": api_detalle,
        "web": web_detalle,
    }


def main() -> int:
    api = os.environ["API_HEALTH"]
    web = os.environ["WEB"]
    ventana = int(os.environ.get("VENTANA_MIN", "330")) * 60
    cada = int(os.environ.get("CADA_SEG", "900"))
    salida = os.environ.get("SALIDA", "comprobaciones.jsonl")
    inicio = time.monotonic()
    fallas = 0
    n = 0
    while True:
        resultado = comprobar(api, web)
        n += 1
        fallas += not resultado["ok"]
        with open(salida, "a", encoding="utf-8") as f:
            f.write(json.dumps(resultado, ensure_ascii=False) + "\n")
        estado = "en línea" if resultado["ok"] else "CAÍDA"
        print(f"{resultado['hora']} {estado} | API: {resultado['api']} | web: {resultado['web']}", flush=True)
        siguiente = n * cada  # a tiempo fijo desde el inicio, para que la demora de las consultas no se acumule
        if siguiente > ventana:
            break
        time.sleep(max(0.0, siguiente - (time.monotonic() - inicio)))
    print(f"{n} comprobaciones, {fallas} caídas")
    return 1 if fallas else 0


if __name__ == "__main__":
    sys.exit(main())
