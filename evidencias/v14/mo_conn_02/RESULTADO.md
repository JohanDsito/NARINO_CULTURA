# MO-CONN-02 — la app en red lenta (2G / GPRS) — 2026-12-01, ELI-NX9 (Android 17, API 37)

**Cómo se simuló la red.** El teléfono no permite limitar la red sin root, así que el tráfico de la app pasa por un
proxy en el PC que impone una red tipo GPRS: **~50 kbps por sentido y ~500 ms de latencia** al empezar cada ráfaga
(`proxy_lento.py`). La ruta es teléfono → `adb reverse tcp:8000 tcp:8001` → proxy en el 8001 → backend local con
`seed_demo` en el 8000.

| Paso del caso | Medido | Criterio | Cumple |
|---|---|---|---|
| Iniciar sesión y abrir el Catálogo | primera obra a los **3,97 s** | ≤ 30 s | Sí |
| Indicadores de carga | se ven los esqueletos (`CatalogSkeletonCard`) mientras carga | visibles | Sí |
| Marcar un favorito | en pantalla a los **0,22 s** (optimista); guardado en el backend a los **3,1 s** | respuesta sin bloqueo | Sí |
| Crashes o timeouts sin mensaje | ninguno | — | Sí |

**Resultado: PASA.** Archivos: `proxy_lento.py`, `mo_conn_02_red_lenta_test.dart` y `salida_prueba.txt`.
