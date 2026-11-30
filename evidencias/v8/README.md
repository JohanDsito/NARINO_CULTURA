# Evidencias v8

Sacadas por C el 2026-11-30 de un solo commit etiquetado:

- **Etiqueta:** `evidencias-v8`
- **Commit:** `9e04c4766bb8b9c6a5dcfaee70751cea05148467`, el `develop` con todo el código del cierre (V-0006). Sobre
  v7 suma:
  - **#293:** la app edita y borra un evento propio;
  - **#294:** la app registra la vista de una obra musical;
  - **#289 y #290:** refactor de los tipos de aviso y de evento;
  - **#288 (documentación) y #291 (CI).**
- **Después de la etiqueta** solo puede entrar el #292, que cambia `docs/` y ningún código. Ninguna cifra de esta
  carpeta cambia con él.
- **Entorno:** Python 3.12.16, Node 24.21.0 y Flutter 3.44.4, las mismas versiones que la CI. La web y la app se
  corrieron con `TZ=UTC`, como en la CI.

Todas las cifras salen de las salidas completas de esta carpeta. No hay cifras escritas a mano.

## Cifras

| Suite | Pruebas | Cobertura | Archivo |
|---|---|---|---|
| Backend (Django + DRF) | 1121, todas OK | **100 %**: 4703 sentencias y 1372 ramas. Los 6 grupos críticos (pagos, subastas, eventos, usuarios, tienda e IA) al 100 % | `01_backend.txt` |
| Web (React + Vitest) | 944 de 944 | **100 % en las 4 métricas**: 2697/2697 sentencias, 2254/2254 ramas, 1112/1112 funciones y 2451/2451 líneas | `02_web.txt` |
| App (Flutter) | 2212 de 2212 | **100 %**: 12 117/12 117 líneas (DA) y 3735/3735 ramas (BRDA) | `03_app.txt` |
| e2e (Playwright, Chromium, como la CI) | 8 de 8 | — | `04_e2e_chromium.txt` |
| e2e en los 3 navegadores (Chromium, Firefox y WebKit) | 24 de 24 (8 × 3), 0 fallos | — | `05_e2e_3_navegadores.txt` y `_detalle.txt` |

Además:
- **Backend:** `ruff`, sin errores; `makemigrations --check`, sin migraciones pendientes.
- **Web:** `tsc -b` y `eslint`, sin errores; `vite build` correcto.
- **App:** `flutter analyze`, sin avisos.

## Matriz de paridad

`matriz_paridad.md` tiene 52 funciones por área, con su estado en el backend, la web y la app, y el PR que cerró cada
diferencia. Cada celda se verificó contra el código del commit etiquetado.
- **No falta ninguna.** Las dos que quedaban en v7 se cerraron con el #293 y el #294.
- **Por decisión (ESTADO.md §3):** la administración solo en la web, la verificación de correo por el enlace, y otras.

## Cómo se reproduce

```
git checkout evidencias-v8
```

Después se corren los comandos de CLAUDE.md §5 en cada proyecto: los de la web y la app con `TZ=UTC`.

**e2e:**
- Postgres 16, `migrate` y `seed_demo --confirmar`;
- `daphne` en el puerto 8000;
- `vite build` con `VITE_API_BASE_URL=http://127.0.0.1:8000` y `vite preview` en el puerto 4173;
- `npm run e2e`.

**Los 3 navegadores:** el mismo backend y la misma web, y Playwright desde la imagen oficial, que trae las librerías
del sistema:

```
docker run --rm --network host mcr.microsoft.com/playwright:v1.49.1-noble \
  npx playwright test --config playwright.navegadores.config.ts
```
