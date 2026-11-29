#!/bin/sh
# Espera a que no queden migraciones pendientes antes de arrancar el worker de Celery.
#
# En Railway `web` y `worker` arrancan a la vez y solo `web` corre `migrate`: sin esta espera, el worker (y su
# beat) podría usar el esquema viejo. Este script NO ejecuta `migrate` (así nunca corre en los dos procesos).
#
# Variables opcionales: MIGRATION_WAIT_ATTEMPTS (intentos, por defecto 60) y MIGRATION_WAIT_SECONDS (pausa entre
# intentos, por defecto 5): hasta 5 minutos de espera. Debe ejecutarse desde narinocultura_backend/.

intentos="${MIGRATION_WAIT_ATTEMPTS:-60}"
pausa="${MIGRATION_WAIT_SECONDS:-5}"

intento=1
while [ "$intento" -le "$intentos" ]; do
  if python manage.py migrate --check >/dev/null 2>&1; then
    echo "Migraciones al día: el worker puede arrancar."
    exit 0
  fi
  echo "Migraciones pendientes o base de datos sin responder (intento $intento de $intentos); reintento en ${pausa}s..."
  sleep "$pausa"
  intento=$((intento + 1))
done

echo "ERROR: tras $intentos intentos siguen pendientes las migraciones. Revisa el despliegue del servicio web (migrate) y reinicia el worker." >&2
exit 1
