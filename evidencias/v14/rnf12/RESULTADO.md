# RNF12: disponibilidad (≥ 99 % mensual). Cifras al 2026-12-01, 02:48Z

| Fuente | Comprobaciones | En línea | Disponibilidad | Periodo |
|---|---|---|---|---|
| GitHub Actions (`disponibilidad.yml`, `tools/disponibilidad/disponibilidad.py --json`) | 1 | 1 | 100 % | 2026-11-30 21:14Z, la corrida manual |
| Monitor local de C (`evidencias/v13/rnf12_monitor_local.jsonl`) | 16 | 16 | 100 % | 2026-11-30 23:11Z a 2026-12-01 02:48Z, cada 15 min |

**Qué comprueba el monitor local.** Hace lo mismo que el workflow y en cada comprobación guarda la hora, el resultado de la API y el código HTTP de la web:
- `GET /health/` con `status: ok`, y la base de datos y la caché en `ok`;
- `GET` de la web, con código 200.

No hay reintentos.

**Por qué el workflow casi no tiene corridas.** El `schedule` de GitHub no se disparó, ni siquiera fuera de la hora en punto (#340). Por decisión de V, el monitor local es la fuente.

**Cómo leer la cifra.** Son unas 3,6 horas de datos. La meta es mensual, así que esto es un indicio, no la verificación: RNF12 queda **Parcial con datos**, sin caídas observadas. El monitor sigue corriendo y la cifra se puede recalcular con el mismo archivo.
