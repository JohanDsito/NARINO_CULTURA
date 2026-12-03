# Evidencias v15: el código de la versión 1.10.0

Sacadas por C el 2026-12-03 (V-0026) de un solo commit etiquetado:

- **Etiqueta:** `evidencias-v15`, el mismo commit que `v1.10.0`.
- **Commit:** `db080fe24e673c34b9f0978cbea83800895ba23b`, la fusión del #502 (release 1.10.0) en `main`. Trae el
  rediseño del panel de administración (#504) y las tarjetas por rol (#505).
- **Entorno:** Python 3.12.16, Node 24.21.0 y Flutter 3.44.4, las mismas versiones que la CI. La web y la app se
  corrieron con `TZ=UTC`, como en la CI.

Las salidas están completas, sin recortar. Solo se acortaron las rutas locales a `<repo>`, `<venv>`, `<wt>` y
`<home>`. Todas las cifras de esta página salen de esos archivos.

## Cifras

| Suite | Pruebas | Cobertura | Archivo |
|---|---|---|---|
| Backend (Django + DRF) | 1420, todas OK | **100 %**: 6129/6129 sentencias y 1828/1828 ramas. Los 6 grupos críticos al 100 % | `01_backend.txt` |
| Web (React + Vitest) | 1209 de 1209, en 150 archivos | **100 % en las 4 métricas**: 3742/3742 sentencias, 2900/2900 ramas, 1570/1570 funciones y 3332/3332 líneas | `02_web.txt` |
| App (Flutter) | 2482 de 2482, 0 omitidas | **100 %**: 13 342/13 342 líneas (DA) y 4246/4246 ramas (BRDA) | `03_app.txt` |
| e2e, Chromium (como la CI) | 11 de 11, en 27,0 s | — | `04_e2e_chromium.txt` |
| e2e, 3 navegadores (Chromium, Firefox y WebKit) | 33 de 33 (11 × 3), en 1,9 min | — | `05_e2e_3_navegadores.txt` |

Además:
- **Backend:** `ruff` sin errores y `makemigrations --check` sin migraciones pendientes.
- **Web:** `tsc -b` y `eslint` sin errores, y `vite build` correcto.
- **App:** `flutter analyze` sin avisos («No issues found!»).

**Pruebas por aplicación del backend.** Son las que descubre `manage.py test apps`, contadas por el archivo de cada
una con `pruebas_por_app.py`. Las de las clases heredadas cuentan una vez por cada clase que las corre, así que el
total es igual al «Ran 1420 tests».

| Aplicación | Pruebas | Archivos |
|---|---|---|
| administration | 67 | 5 |
| artists | 118 | 10 |
| artworks | 102 | 7 |
| auctions | 120 | 11 |
| events | 153 | 10 |
| marketplace | 144 | 11 |
| music_discovery | 90 | 6 |
| musicians | 76 | 5 |
| notifications | 142 | 7 |
| payments | 77 | 6 |
| pilot | 21 | 1 |
| system | 118 | 12 |
| users | 192 | 11 |
| **Total** | **1420** | **102** |

**API** (`07_api.txt`; lo sacó `manage.py spectacular` y lo contó `api.py`; el esquema es `esquema_openapi.json`):

| Concepto | Cifra |
|---|---|
| Rutas REST bajo `/api/v1/` | 91 |
| Operaciones HTTP en el esquema, con `/health/` | 139 |
| Operaciones HTTP en el esquema, sin `/health/` | 138 |
| Operaciones por método | GET 54, POST 47, DELETE 16, PATCH 12 y PUT 10 |
| Rutas WebSocket | 1: `ws/auctions/<id>/` |
| Aplicaciones de Django | 27 instaladas, 13 propias (`apps.*`) |
| Modelos propios (entidades) | 34 |

**Repositorio** (`08_repositorio.txt`). Se cuenta todo lo alcanzable desde la etiqueta: la historia de `develop`
hasta la release, más las fusiones de las releases en `main`.

| Concepto | Cifra |
|---|---|
| Commits | 977 |
| Commits sin fusiones | 753 |
| Commits de fusión | 224 |
| Commits «Merge pull request #N» en la historia | 198 |
| PR fusionados según GitHub, hasta la hora del commit | 222 en total: 175 a `develop` y 46 a `main` |
| Valery Rosero (Valery Rosero + Valery-Rosero) | 565 commits sin fusiones (75,0 %) |
| Juan Manuel cabrera | 94 (12,5 %) |
| Johan Delgado (Johan Delgado + Johan D) | 94 (12,5 %) |

**Conventional Commits** en los últimos 300 commits sin fusiones, del 2026-11-29 al 2026-12-03: **297 de 300** llevan
el prefijo.

| Tipo | Commits |
|---|---|
| fix | 99 |
| feat | 83 |
| test | 33 |
| docs | 24 |
| chore | 23 |
| refactor | 22 |
| perf | 6 |
| ci | 6 |
| build | 1 |

Los 3 sin prefijo están listados en el archivo: dos `hotfix(media)` y uno del panel de administración.

## Producción y web publicada (1.10.0)

**Verificación de producción** (`06_produccion.txt`):
- la API responde `info.version` 1.10.0, y `/health/` da 200 con base de datos y caché en ok;
- la web `https://narinocultura.uk/` da 200;
- el APK de la Release `v1.10.0` se descarga con 200 (63 118 663 bytes), su sha256 es igual al del APK subido, y
  `aapt2` dice `uk.narinocultura.app` 1.10.0 (20).

**Lighthouse 12.1.0, móvil.** Son tres corridas por página sobre `https://narinocultura.uk` entre las 12:58 y las
12:59 UTC (07:58 y 07:59 en Colombia). La tabla da la mediana; `lighthouse/resumen.txt` tiene cada corrida con su
hora y su archivo.

| Página | Rendimiento | Accesibilidad | LCP | CLS | TBT | FCP |
|---|---|---|---|---|---|---|
| `/` | 83 | 100 | 3,10 s | 0,000 | 318 ms | 2,63 s |
| `/artworks` | 63 | 100 | 5,32 s | 0,000 | 435 ms | 3,28 s |
| `/artworks/<id>` («Acordes del Galeras», con imagen) | 68 | 100 | 5,00 s | 0,000 | 288 ms | 3,66 s |

Buenas prácticas y SEO dan 100 en las 9 corridas.

**axe-core 4.14.1** (`axe/`) se corrió completo: WCAG 2.0 y 2.1, niveles A y AA, en las 16 páginas públicas y en los
dos temas, o sea 32 análisis.
- **Tema oscuro:** 0 violaciones.
- **Tema claro:** 3 violaciones, todas `color-contrast` en la misma pieza: el chip de un evento dentro del calendario
  («Tributo»), en `/` (2 nodos) y en `/events` (1 nodo).
  - Mide **4,44:1** y se pide 4,5:1: texto `#c82800` sobre fondo `#f2e2df`, a 12 px.
  - Se arregla en `develop` con su prueba.

## Capturas

Las 7 capturas que pidió V-0026 están en `capturas/`, con sus scripts. El detalle está en la solicitud.

## Cómo se reproduce

```
git checkout evidencias-v15
```

- **Backend, web y app:** los comandos de CLAUDE.md §5. Cada archivo empieza con el comando exacto.
- **e2e:** Postgres 16, `migrate` y `seed_demo --confirmar`; `daphne` en el puerto 8000; `vite build` con
  `VITE_API_BASE_URL=http://127.0.0.1:8000` y `vite preview` en el puerto 4173. Luego `npx playwright test` para
  Chromium. Para los 3 navegadores, la imagen oficial `mcr.microsoft.com/playwright:v1.49.1-noble` con
  `--config playwright.navegadores.config.ts`; el comando completo está en el archivo.
- **Lighthouse:** `npx @lhci/cli@0.14.0 collect --config=lighthouserc.json` con las tres URL, y después
  `python3 lighthouse/resumen_publicada.py lighthouse`.
- **axe:**

  ```
  WEB=https://narinocultura.uk API=https://narinocultura-production.up.railway.app node axe/axe_completo.cjs <node_modules> <axe.min.js> <salida.json>
  ```
