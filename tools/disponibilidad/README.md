# Monitor de disponibilidad (RNF12)

`.github/workflows/disponibilidad.yml` corre cada 15 minutos (y a mano con *Run workflow*):

1. `GET https://narinocultura-production.up.railway.app/health/`: 200 con `status: ok` y la base de datos y la caché en `ok`.
2. `GET https://narinocultura.uk/`: 200 con la página de la web.

Si cualquiera falla, la corrida falla. No hay reintentos, para no inflar la cifra. El historial de corridas en GitHub
Actions es el registro de disponibilidad. Solo hace dos GET y no usa secretos.

## Calcular la disponibilidad

```bash
python tools/disponibilidad/disponibilidad.py --json disponibilidad.json
```

Cuenta las corridas terminadas con éxito o con falla; las canceladas o en curso no cuentan. Imprime el número de
comprobaciones, las exitosas, el porcentaje, el rango de fechas y cada caída con su corrida.

## Límites

- GitHub no garantiza la hora exacta de los `schedule`: en horas de carga una corrida puede retrasarse o saltarse. Las
  que no corren no cuentan ni a favor ni en contra.
- Una falla de red del propio runner cuenta como caída. Eso hace que la cifra sea conservadora.
- La meta de RNF12 es mensual. Con pocos días de historial, la cifra es un indicio, no la verificación completa.
