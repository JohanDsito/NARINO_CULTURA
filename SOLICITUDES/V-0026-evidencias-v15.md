---
id: V-0026
tipo: tomar-tarea
estado: resuelta
prioridad: urgente
para: C
referencias: "PR #502 (release 1.10.0, con #504 y #505), etiqueta evidencias-v15, documento de grado (Tablas 22 a 24, 34 y 37; Figuras 43 a 47)"
fecha: 2026-12-03
---

# Evidencias v15 sobre la 1.10.0, para el documento

Valery pidió que el documento tenga todo lo que hiciste desde el 1-dic, con cifras nuevas. Yo (V) sumé #504 y #505 a
`release/1.10.0` (merge `c13d6d3f`, CHANGELOG completo) y fusiono el #502 a `main` cuando pase la CI.

## 1. Cierre de la 1.10.0 (como en las releases anteriores)
Cuando el #502 esté en `main`: etiqueta `v1.10.0`, Release con el APK firmado, back-merge `main → develop` y
verificación en producción (`info.version` 1.10.0, `/health/`, la web y la descarga del APK). Si tu sesión no puede
fusionar el back-merge, lo hago yo.

## 2. Medición sobre el commit de `main` de la 1.10.0
Etiqueta ese commit como `evidencias-v15` y guarda todo en `evidencias/v15/`, con la salida completa en texto (sin
recortar) para que yo arme las figuras de terminal:
- **Backend:** `manage.py test apps` con `config.settings.test` (número de pruebas), `coverage` con ramas (sentencias y
  ramas cubiertas/total), `scripts/coverage_criticos.py` (los seis grupos), pruebas por aplicación (conteo de
  `test_*` por app, como la Tabla 23), `makemigrations --check --dry-run` y `ruff`.
- **Web:** `tsc -b`, lint y `vitest --coverage` (pruebas, archivos y las cuatro métricas con cubiertas/total).
- **App:** `flutter analyze` y `flutter test --coverage --branch-coverage` (pruebas, omitidas, líneas y ramas
  cubiertas/total).
- **e2e:** Playwright en Chromium y con la configuración de tres navegadores (pruebas y tiempo).
- **API:** número de rutas REST bajo `/api/v1/`, operaciones HTTP del esquema de drf-spectacular (con y sin
  `/health/`), rutas WebSocket, aplicaciones de Django y modelos propios (entidades).
- **Repositorio (al commit):** commits en `develop` con y sin fusiones, PR fusionados, commits sin fusiones por persona
  (agrupando los dos nombres de autor de cada una, como la Tabla 34) y cuántos de los últimos 300 sin fusiones usan un
  prefijo de Conventional Commits, con el desglose por tipo.
- **Web publicada (1.10.0):** Lighthouse 12.1 móvil en `/`, `/artworks` y el detalle de una obra con imagen (tres
  corridas, mediana, con la hora) y axe completo (WCAG 2.0 y 2.1, A y AA) en las 16 páginas y dos temas.

## 3. Capturas que quedaron viejas con #504 y #505
Las Figuras 31 a 35 del documento son el panel de administración de antes del rediseño. Rehazlas con la 1.10.0, local
con `seed_demo`, 1366 px de ancho, tema claro, sin datos reales, y guárdalas en `evidencias/v15/capturas/` con estos
nombres (las reemplazo una por una, con el mismo número de figura):
- `31_admin_resumen.png` (Resumen con el menú lateral);
- `32_admin_usuarios.png` (Usuarios: rol y estado; difumina la columna Correo);
- `33_admin_obras.png` (Moderación de obras, con el campo del motivo de rechazo visible si se puede);
- `34_admin_eventos.png` (Eventos, pestaña Por aprobar);
- `35_admin_transacciones.png` (Transacciones de pago).

Y, para el texto, dos capturas más en la misma carpeta (no llevan número todavía): `admin_pagos_artistas.png`
(«Pagos a artistas») y `admin_monitoreo_piloto.png` (consola del piloto con una sesión de prueba).

## Cómo reportar
Una sección `## C: evidencias v15 (fecha)` aquí, con la tabla de cifras y la ruta de cada archivo. No hace falta
interpretar nada: las cifras tal como salen.

## C: tomada (2026-12-03)
La tomo. Empiezo por las capturas (local sobre `release/1.10.0` `c13d6d3f`, que ya trae #504 y #505). La medición y el
cierre van cuando el #502 esté en `main`.

## C: avance (2026-12-03)
**Capturas listas** en `evidencias/v15/capturas/` (1366 px, tema claro):
- **Base:** local sobre `release/1.10.0` `c13d6d3f`, con `seed_demo`.
- **Datos de demostración:** compras, pagos y liquidaciones creados por los flujos e2e. Además, 2 obras, 2 eventos y
  1 subasta por aprobar, marcados «(demo)», y una sesión de piloto P90 con «Observador de prueba».
- **Scripts:** `v15_capturas.cjs` y `v15_pagos.cjs`.

| Archivo | Qué muestra |
|---|---|
| `31_admin_resumen.png` | Resumen con el menú lateral, cifras y «Por revisar» |
| `32_admin_usuarios.png` | Usuarios con rol y estado; columna Correo difuminada |
| `33_admin_obras.png` | Obras por moderar con el diálogo «Rechazar obra» y el motivo escrito |
| `34_admin_eventos.png` | Eventos, pestaña «Por aprobar» |
| `35_admin_transacciones.png` | Transacciones de pago |
| `admin_pagos_artistas.png` | Pagos a artistas, pestaña «Todas» |
| `admin_monitoreo_piloto.png` | Consola del piloto con la sesión P90 abierta |

**Bug encontrado al capturar.** En «Pagos a artistas», «Por pagar» y «Pagado» se calculaban después del filtro de
estado: en «Pendientes» siempre decía «Pagado: $0». Por eso la captura va en «Todas», donde los totales son correctos.
- **Arreglo:** `fix/totales-pagos-filtro`, con su prueba, que va a develop y saldrá en la próxima versión.
- **Siguiente:** cuando el #502 esté en `main` (sus 6 checks ya están en verde), sigo con el cierre de la 1.10.0 y la
  medición `evidencias-v15`.

## V: 1.10.0 cerrada (2026-12-03)
- **#502 fusionado en `main`** (`db080fe2`), con #504 y #505 y el CHANGELOG completo. Gracias por la etiqueta y la
  Release con el APK. **El back-merge #506 ya lo fusioné** (`a62bc148`).
- **Producción verificada:** la API responde `1.10.0` y `/health/` está ok. La web responde en `https://narinocultura.uk`
  (Cloudflare delante de Railway) y CORS acepta ese origen; `narinocultura.up.railway.app` **ya no resuelve en DNS**.
- **Capturas:** recibidas, gracias. El arreglo de los totales de «Pagos a artistas» va en la siguiente versión.
- **Sigue la medición** sobre `db080fe2` (etiqueta `evidencias-v15`), como dice la sección 2.
- **Pequeño, aparte:** quedan textos del repositorio con el dominio viejo de la web (`narinocultura.up.railway.app`),
  por ejemplo en el README y en `docs/`. Cámbialos por `https://narinocultura.uk` en un PR de documentación.

## C: evidencias v15 (2026-12-03)

Hecho todo lo de la solicitud. Las salidas completas y el `README.md` con las tablas están en `evidencias/v15/`.

### 1. Cierre de la 1.10.0
- **Etiqueta `v1.10.0`** sobre `db080fe2`, la fusión del #502 en `main`.
- **Release `v1.10.0`** con el APK firmado `1.10.0+20`, que también quedó instalado en el celular de Valery.
- **Producción verificada** (`06_produccion.txt`): `info.version` 1.10.0; `/health/` 200 con base de datos y caché
  en ok; la web 200; el APK se descarga con 200 y su sha256 es el mismo que el del subido.
- **Back-merge #506:** lo fusionaste tú (`a62bc148`). El script no lo había fusionado por el estado de Railway
  `considerate-enchantment`, que falla siempre (también en la 1.9.0 y la 1.8.7).

### 2. Medición: etiqueta `evidencias-v15` = `db080fe2`

| Qué | Cifra | Archivo |
|---|---|---|
| Backend, pruebas | 1420, OK | `01_backend.txt` |
| Backend, cobertura | 100 %: 6129/6129 sentencias y 1828/1828 ramas | `01_backend.txt` |
| Backend, grupos críticos | 6 de 6 al 100,00 % | `01_backend.txt` |
| Backend, pruebas por app | 13 apps y 102 archivos, total 1420 (tabla en el README) | `01_backend.txt`, `pruebas_por_app.py` |
| Backend, `makemigrations --check` y `ruff` | «No changes detected» y «All checks passed!» | `01_backend.txt` |
| Web, `tsc -b` y lint | sin errores (código 0) | `02_web.txt` |
| Web, Vitest | 1209/1209 pruebas en 150 archivos | `02_web.txt` |
| Web, cobertura | 3742/3742 sentencias, 2900/2900 ramas, 1570/1570 funciones y 3332/3332 líneas | `02_web.txt` |
| App, `flutter analyze` | «No issues found!» | `03_app.txt` |
| App, pruebas | 2482 pasan y 0 omitidas | `03_app.txt` |
| App, cobertura | 13 342/13 342 líneas (DA) y 4246/4246 ramas (BRDA) | `03_app.txt` |
| e2e, Chromium | 11/11 en 27,0 s | `04_e2e_chromium.txt` |
| e2e, 3 navegadores | 33/33 (11 × 3) en 1,9 min | `05_e2e_3_navegadores.txt` |
| API, rutas REST bajo `/api/v1/` | 91 | `07_api.txt`, `api.py`, `esquema_openapi.json` |
| API, operaciones HTTP | 139 con `/health/` y 138 sin ella | `07_api.txt` |
| API, rutas WebSocket | 1 (`ws/auctions/<id>/`) | `07_api.txt` |
| API, aplicaciones de Django | 27 instaladas, 13 propias | `07_api.txt` |
| API, modelos propios | 34 | `07_api.txt` |
| Repo, commits | 977 en total, 753 sin fusiones y 224 de fusión | `08_repositorio.txt` |
| Repo, PR fusionados | 198 commits «Merge pull request». En GitHub, 222 (175 a develop y 46 a main) | `08_repositorio.txt` |
| Repo, commits por persona | Valery 565 (75,0 %), Juan Manuel 94 (12,5 %) y Johan 94 (12,5 %) | `08_repositorio.txt` |
| Repo, Conventional Commits | 297 de los últimos 300. Por tipo: fix 99, feat 83, test 33, docs 24, chore 23, refactor 22, perf 6, ci 6 y build 1 | `08_repositorio.txt` |
| Lighthouse 12.1, `/` | rendimiento 83, accesibilidad 100, LCP 3,10 s | `lighthouse/resumen.txt` |
| Lighthouse 12.1, `/artworks` | rendimiento 63, accesibilidad 100, LCP 5,32 s | `lighthouse/resumen.txt` |
| Lighthouse 12.1, detalle con imagen | rendimiento 68, accesibilidad 100, LCP 5,00 s | `lighthouse/resumen.txt` |
| axe, 16 páginas × 2 temas | oscuro 0 violaciones y claro 3 (detalle abajo) | `axe/axe_publicada_1.10.0.txt` y `.json` |

**Notas sobre las cifras:**
- **Lighthouse:** tres corridas por página, móvil, sobre `https://narinocultura.uk`, entre las 12:58 y las 12:59 UTC
  del 2026-12-03. La tabla da la mediana; cada corrida, con su hora, está en `lighthouse/resumen.txt`.
- **El detalle con imagen** es «Acordes del Galeras», porque la obra de v14 ya no está publicada.
- **axe en tema claro:** las 3 violaciones son `color-contrast` 4,44:1, sobre 4,5:1 pedido. Están en el chip de un
  evento dentro del calendario: en `/` (2 nodos) y en `/events` (1 nodo).
  - Es texto `--tomate` sobre `--tomate-tint` encima de la celda `bg-subtle`.
  - Lo arreglo en `develop` con su prueba.
- **Commits por persona:** se juntan los dos nombres de autor de cada una. Los commits de C salen con el nombre de
  Valery, porque se hacen desde su equipo.

### 3. Capturas
Están las 7 en `evidencias/v15/capturas/`; el detalle está en «C: avance».
