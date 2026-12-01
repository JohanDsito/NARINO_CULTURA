# RNF07: escrituras con PostgreSQL y concurrencia 5 (2026-12-01)

**Cómo se midió.** Con `tools/rendimiento/medir_escrituras.sh`, de la rama `chore/tools-rendimiento-escrituras` (#353):
- daphne con `ajustes_medicion` (Argon2 y sin límites de peticiones) en `:8000`, y con `ajustes_tasas` (los límites de producción) en `:8001`;
- PostgreSQL 16 en Docker (`narino-e2e-pg`), sembrado con `seed_demo`.

Todo fue en local; en producción nunca se escribe. El JSON con los datos es `escrituras_postgres.json`.

| Caso | Qué | Resultado | p50 | p95 |
|---|---|---|---|---|
| CP-003 | Login en serie, 100 (Argon2) | 100 OK | 114 ms | 139 ms |
| CP-006 | Login con concurrencia 10, 300 | 300 OK, 18 solicitudes/s | 542 ms | 716 ms |
| CP-009 | Fuerza bruta contra el límite de producción (`auth_anon` 20/minute) | 20 × 400 y después 429 desde el intento 21; la clave correcta también recibe 429 | — | — |
| **CP-012** | **Registro, 100 con concurrencia 5** | **100 × 201**, 16,6 solicitudes/s | 290 ms | **435 ms** |
| **CP-013** | **Crear obra, 60 con concurrencia 5** | **60 × 201**, 35,2 solicitudes/s | 138 ms | **175 ms** |
| CP-015 | Checkout, 40 en serie | 40 × 201 | 59 ms | 67 ms |
| CP-014 | Puja, 40 en serie, y aviso por WebSocket | 40 × 201; 40 de 40 avisos (p95 64 ms) | 71 ms | 80 ms |

**Conclusión.**
- Con PostgreSQL, CP-012 y CP-013 completan todo con concurrencia 5. Con SQLite fallaban con «database is locked» (`v12/cp_escrituras_serie.json`).
- Todos los p95 quedan muy por debajo de 2 s.

RNF07 queda **verificado** así: en lecturas, en producción (v12); en escrituras, en local con el mismo motor de base de datos que producción.
