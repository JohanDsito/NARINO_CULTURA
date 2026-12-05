# Monitor de disponibilidad (RNF12)

`.github/workflows/disponibilidad.yml` corre `comprobar.py`, que cada 15 minutos, durante 5 h 30 min, consulta:

1. `GET https://narinocultura-production.up.railway.app/health/`: 200 con `status: ok` y la base de datos y la caché en `ok`.
2. `GET https://narinocultura.uk/`: 200 con la página de la web.

Cada comprobación queda como una línea de `comprobaciones.jsonl`, que la corrida sube como artefacto (90 días). Si
alguna falla, la corrida termina en falla. No hay reintentos, para no inflar la cifra. Al terminar, la corrida lanza la
siguiente con `workflow_dispatch`, así que el monitoreo es continuo; un cron cada 6 horas la vuelve a arrancar si la
cadena se corta. Para detenerla, desactiva el workflow en GitHub Actions. Solo hace GET y no usa secretos.

Por qué no un cron cada 15 minutos: GitHub no garantiza los `schedule` y los descarta con carga. Entre el 30 de
noviembre y el 5 de diciembre de 2026, el cron `7,22,37,52 * * * *` disparó 7 corridas, de unas 550.

## Calcular la disponibilidad

```bash
python tools/disponibilidad/disponibilidad.py --json disponibilidad.json
```

Descarga el artefacto de cada corrida y cuenta cada comprobación. Las corridas anteriores al 5 de diciembre de 2026 hacían
una sola comprobación y no tienen artefacto: cuentan por su resultado. Las corridas en curso y las canceladas sin artefacto
no cuentan. Imprime el número de comprobaciones, las exitosas, el porcentaje, el rango de fechas y cada caída con su
corrida.

## Límites

- Entre una corrida y la siguiente hay un hueco de uno o dos minutos (la cola y el arranque del runner). Si GitHub no
  lanza la siguiente, el hueco dura hasta el próximo cron. Lo que no se comprueba no cuenta ni a favor ni en contra.
- Una falla de red del propio runner cuenta como caída. Eso hace que la cifra sea conservadora.
- La meta de RNF12 es mensual. Con pocos días de historial, la cifra es un indicio, no la verificación completa.
