#!/usr/bin/env bash
# RNF07: mide las escrituras de la API en local, con PostgreSQL (Docker) en vez de SQLite: SQLite bloquea la base con
# concurrencia 5 («database is locked») y producción usa PostgreSQL.
# Uso, desde la raíz del repositorio: tools/rendimiento/medir_escrituras.sh <salida.json>
# Requiere: un PostgreSQL vacío para la medición en DATABASE_URL (por defecto, el contenedor `narino-e2e-pg` del CI en el
# puerto 55432; SE BORRA), el venv del backend activo y Node 20+. Nunca toca producción: los ajustes de e2e se niegan a
# arrancar con una base o un host de Railway, y los scripts solo hablan con 127.0.0.1.
set -euo pipefail
if ss -ltn | grep -qE ":(8000|8001) "; then echo "El puerto 8000 o 8001 está ocupado"; exit 9; fi
SALIDA="$1"
RAIZ="$(cd "$(dirname "$0")/../.." && pwd)"
export DATABASE_URL="${DATABASE_URL:-postgres://narino:narino_e2e@127.0.0.1:55432/narino_e2e}"
export PYTHONPATH="$RAIZ/tools/rendimiento"
procesos=()
limpiar() { for p in "${procesos[@]}"; do kill -- -"$p" 2>/dev/null || true; done; }
trap limpiar EXIT

cd "$RAIZ/Backend/narinocultura_backend"
# Se migra y se siembra con los ajustes de e2e (seed_demo solo corre con ellos); las contraseñas de demostración quedan
# con MD5, y el primer login de cada cuenta las pasa a Argon2 (medir_casos.mjs lo descarta como calentamiento)
DJANGO_SETTINGS_MODULE=config.settings.e2e python manage.py shell -c "
from django.db import connection
with connection.cursor() as c:
    c.execute('DROP SCHEMA public CASCADE; CREATE SCHEMA public;')"
DJANGO_SETTINGS_MODULE=config.settings.e2e python manage.py migrate --noinput > /dev/null
DJANGO_SETTINGS_MODULE=config.settings.e2e python manage.py seed_demo --confirmar > /dev/null
for par in "ajustes_medicion 8000" "ajustes_tasas 8001"; do
  set -- $par
  DJANGO_SETTINGS_MODULE=$1 setsid python -m daphne -b 127.0.0.1 -p "$2" config.asgi:application > /dev/null 2>&1 &
  procesos+=($!)
  curl --silent --fail --retry 30 --retry-delay 1 --retry-connrefused "http://127.0.0.1:$2/health/" > /dev/null
done
ENTORNO="local: daphne + PostgreSQL 16 (Docker), Argon2, seed_demo" node "$RAIZ/tools/rendimiento/medir_casos.mjs" "$SALIDA"
