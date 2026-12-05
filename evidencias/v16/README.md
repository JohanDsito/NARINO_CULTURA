# Evidencias v16: el código de la versión 1.15.0

Sacadas por V entre el 4 y el 5 de diciembre de 2026 (V-0039), sobre un solo commit etiquetado:

- **Etiqueta:** `evidencias-v16`, el mismo commit que `v1.15.0`.
- **Commit:** `e280083e6f6993395a8af2fee049add1ff64ccd9`, la fusión del #619 (release 1.15.0) en `main`. Trae la
  logística de compra de V-0037 (PR #618): entrega, reclamos, pago al artista tras la entrega y Términos y condiciones.
- **Entorno:** Windows 11, Python 3.12.10, Node 24.18.0 y Flutter 3.44.4. La CI usa Linux (ubuntu-latest) con
  Python 3.12 y Flutter 3.44.4. La web y la app se corrieron con `TZ=UTC`, como en la CI.

Las salidas están completas y sin recortar. Cada archivo empieza con el comando exacto.

## Cifras

| Suite | Pruebas | Cobertura | Archivo |
|---|---|---|---|
| Backend (Django + DRF) | 1824 (en la CI: todas OK) | **100 %**: 9486/9486 sentencias y 2825/2825 ramas. Los 6 grupos críticos al 100 % | `01_backend.txt` (local) y `01_backend_ci.txt` (CI) |
| Web (React + Vitest) | 1487 de 1487, en 182 archivos | **100 % en las 4 métricas**: 5046/5046 sentencias, 3980/3980 ramas, 2056/2056 funciones y 4483/4483 líneas | `02_web.txt` |
| App (Flutter) | 2884 de 2884, 0 omitidas | 16 209/16 209 líneas (DA) y **5305/5317 ramas** (BRDA, 99,77 %) | `03_app.txt` |
| App con el PR #622 (solo pruebas) | 2888 de 2888 | **100 %**: 16 209/16 209 líneas y 5317/5317 ramas | `03b_app_con_pr622.txt` |
| e2e, Chromium (como la CI) | 16 de 16, en 1,2 min (en la CI: 16 de 16 en 39,2 s, ejecución 47459674488) | — | `04_e2e_chromium.txt` |
| e2e, 3 navegadores (Chromium, Firefox y WebKit) | 47 de 48 (16 × 3), en 8,7 min; la que falla es de WebKit y es por tiempo (ver abajo) | — | `05_e2e_3_navegadores.txt` |

Además:
- **Backend:** `ruff` sin errores y `makemigrations --check` sin migraciones pendientes.
- **Web:** `tsc -b` y `eslint` sin errores; `vite build` correcto.
- **App:** `flutter analyze` sin avisos («No issues found!»).

### Lo que salió distinto en Windows, y por qué

- **Backend: 6 errores locales, mismo origen.** `01_backend.txt` corre las 1824, pero 6 terminan en error. Las 6 son
  `test_rechaza_el_que_pasa_el_tope` de `system.tests.test_upload_validation`, una por cada tipo de subida.
  - El error es `PermissionError: [WinError 32]`: el `InMemoryStorage` de Django borra el archivo temporal de la
    subida mientras sigue abierto, y Windows no lo deja. Solo pasa con los archivos grandes, que van a disco.
  - En Linux no ocurre. La CI de `e280083` corrió las 1824 con **OK** (`01_backend_ci.txt`, ejecución 47459646726,
    trabajo 145481736510), con la misma cobertura: 9486/9486 y 2825/2825.
  - La cobertura local da lo mismo que la de la CI. El `htmlcov/` de esta carpeta es de la corrida local.
- **Web: 3 fallas por tiempo en la primera corrida.** Esa corrida (`02_web_corrida1_con_carga.txt`) compartió el
  equipo con `pip install`, `migrate` y `seed_demo`. Hubo 3 fallas: dos por tiempo agotado (20 s) y un `waitFor`. La
  repetición con el equipo libre (`02_web.txt`) pasó las 1487.
- **App: 4 fallas de las pruebas, no de la app.** `03_app_e280083_windows_sin_parche.txt` es la corrida tal cual:
  2880 pasan y 4 fallan.
  - Las pruebas arman rutas con `/` y, en Windows, `XFile.name` parte por `\`. El nombre salía con la carpeta.
  - En la CI (Linux) pasan las 2884.
  - El arreglo es solo de pruebas: PR #622 a `develop` (`parche_pr622.diff`). `03_app.txt` es la corrida con ese
    parche sobre `e280083`: 2884 de 2884, con `lib/` igual.
- **App: 12 ramas sin cubrir.** Son los acentos de 10 avisos nuevos de V-0037 en `tipo_aviso_ui.dart` y los `builder`
  de `/terminos` y `/aceptar-terminos` en `app_router.dart`. Ninguna prueba los ejecutaba, y la CI de la app no mide
  cobertura. El segundo commit del PR #622 (`parche_pr622_2.diff`) los prueba. `03b_app_con_pr622.txt` es la corrida
  con los dos commits: 2888 de 2888, contando las 4 nuevas, y 5317 de 5317 ramas.

- **e2e: la lista de usuarios dependía de la base.** La primera corrida
  (`04_e2e_chromium_corrida1.txt` y `05_e2e_3_navegadores_corrida1_base_usada.txt`, sobre la misma base) dio 16 de 16
  en Chromium y 45 de 48 en los tres navegadores. «el administrador ve la lista de usuarios» falló en Firefox y WebKit
  porque la lista pagina de a 20 desde la cuenta más nueva: con las cuentas que crean las demás pruebas, las de
  `seed_demo` quedan en otra página. El arreglo, también en el PR #622 (`parche_pr622_3.diff`, solo `e2e/`), las busca
  como lo haría el administrador. Las corridas finales usan ese arreglo y una base nueva cada una, como la CI.
- **e2e: WebKit en Windows va lento.** En la corrida final, «una compra pagada se liquida…» pasó en Chromium (18,9 s) y
  en Firefox (31,1 s), y en WebKit llegó al límite de 60 s. Sola y con un límite de 180 s pasa completa en 58,6 s
  (`05b_diagnostico_liquidaciones_webkit.txt`). No es una falla del flujo: es la velocidad de WebKit en Windows. La v15
  la corrió en la imagen oficial de Playwright (Linux) y pasó.

### Pruebas por aplicación del backend

Salen de `01b_pruebas_por_app.txt`. Son las que descubre `manage.py test apps`, contadas con `pruebas_por_app.py` por
el archivo de cada una. La suma da el «Ran 1824 tests».

| Aplicación | Pruebas | Archivos |
|---|---|---|
| administration | 72 | 6 |
| artists | 127 | 11 |
| artworks | 112 | 9 |
| auctions | 168 | 12 |
| events | 154 | 10 |
| marketplace | 145 | 11 |
| music_discovery | 90 | 6 |
| musicians | 84 | 6 |
| notifications | 142 | 7 |
| payments | 83 | 6 |
| pilot | 111 | 6 |
| shipping | 135 | 6 |
| system | 130 | 16 |
| users | 271 | 16 |
| **Total** | **1824** | **128** |

### API

Sale de `07_api.txt`: el esquema lo generó `manage.py spectacular --validate` y lo contó `api.py`. El esquema está en
`esquema_openapi.json`.

| Concepto | Cifra |
|---|---|
| Rutas REST bajo `/api/v1/` | 132 |
| Operaciones HTTP en el esquema, con `/health/` | 185 |
| Operaciones HTTP en el esquema, sin `/health/` | 184 |
| Operaciones por método | POST 70, GET 68, DELETE 19, PATCH 14 y PUT 14 |
| Rutas WebSocket | 1: `ws/auctions/<id>/` |
| Aplicaciones de Django | 28 instaladas, 14 propias (`apps.*`) |
| Modelos propios (entidades) | **42** |

Son 42 modelos y no 41, como decía el documento: allí se contaba uno de menos desde la 1.12.0. La v15 contó 34 en la
1.10.0; la 1.12.0 sumó 2 (`PilotResponse` y `PilotIncident`) y la 1.15.0 sumó 6, los de `shipping`.

### Repositorio

Sale de `08_repositorio.txt`. Se cuenta todo lo alcanzable desde la etiqueta.

| Concepto | Cifra |
|---|---|
| Commits | 1263 |
| Commits sin fusiones | 974 |
| Commits de fusión | 289 |
| Commits «Merge pull request #N» en la historia | 259 |
| PR fusionados según GitHub, hasta la hora del commit (01:11:03 UTC del 5-dic) | 283 en total: 211 a `develop` y 53 a `main` |
| Valery Rosero (Valery Rosero + Valery-Rosero) | 786 commits sin fusiones (80,7 %) |
| Johan Delgado (Johan Delgado + Johan D) | 94 (9,7 %) |
| Juan Manuel cabrera | 94 (9,7 %) |

**Conventional Commits.** En los últimos 300 commits sin fusiones, del 2026-11-30 al 2026-12-04, **292 de 300** llevan
el prefijo:

| Tipo | Commits |
|---|---|
| feat | 95 |
| fix | 82 |
| docs | 75 |
| test | 17 |
| chore | 15 |
| refactor | 4 |
| ci | 3 |
| build | 1 |

Los 8 sin prefijo están en el archivo:
- cinco del #511, que empiezan con el área: «CHANGELOG:», «e2e:», «App:», «Web:» y «Subastas:»;
- uno del panel de administración;
- los dos `hotfix(media)`.

### Ejecuciones de la CI

Sale de `09_ci.txt`; la lista completa está en `09_ci_runs.tsv`. Cubre del 20 de noviembre a las 01:30 UTC del 5-dic:
la 1.15.0 se fusionó a las 01:11.

| Concepto | Cifra |
|---|---|
| Ejecuciones | 1220 |
| Por flujo | Frontend 361, Mobile 329, Backend 295, E2E y Lighthouse 228, Disponibilidad de producción 7 |
| Por evento | pull_request 802, push 411, schedule 6, workflow_dispatch 1 |
| Por conclusión | success 1176, cancelled 33, failure 11 |

## Producción y web publicada (1.15.0)

**Verificación de producción** (`06_produccion.txt`, 2026-12-04 22:45 en Colombia):
- la API responde `info.version` 1.15.0;
- `/health/` da 200, con la base de datos y la caché en ok;
- la web `https://narinocultura.uk/` da 200;
- el APK de la Release `v1.15.0` se descarga con 200 (64 739 879 bytes);
- su sha256 es igual al del APK subido: `978bbfba…a0a537`;
- `aapt2` dice `uk.narinocultura.app` 1.15.0 (27).

**Lighthouse 12.1.0, móvil.** Son tres corridas por página sobre `https://narinocultura.uk`, entre las 03:55 y las
03:57 UTC del 5-dic (22:55 a 22:57 del 4-dic en Colombia). Se usó la misma obra con imagen de la v15. La tabla da la
mediana; `lighthouse/resumen.txt` tiene cada corrida con su hora y su archivo.

| Página | Rendimiento | Accesibilidad | LCP | CLS | TBT | FCP |
|---|---|---|---|---|---|---|
| `/` | 85 | 100 | 3,48 s | 0,000 | 260 ms | 2,98 s |
| `/artworks` | 85 | 100 | 4,13 s | 0,000 | 63 ms | 1,91 s |
| `/artworks/<id>` («Acordes del Galeras», con imagen) | 90 | 100 | 3,33 s | 0,000 | 88 ms | 2,01 s |

Buenas prácticas y SEO dan 100 en las 9 corridas. El LCP no llega a la meta de 2,5 s en ninguna de las tres páginas.

**Lecturas de la API** (`lecturas/`), con `tools/rendimiento/medir_api.py`, solo GET:

| Entorno | Solicitudes | Concurrencia | p50 | p95 | p99 | Ritmo | Errores |
|---|---|---|---|---|---|---|---|
| Producción (1.15.0, Railway) | 300 | 5 | 200,30 ms | 244,86 ms | 259,90 ms | 25,06/s | 0 % |
| Local (`runserver --noreload`, DEBUG=False, SQLite, caché en memoria, sin límites) | 1000 | 10 | 27,61 ms | 73,02 ms | 118,99 ms | 311,92/s | 0 % |

- **Datos al medir.** En producción había 2 obras, 2 eventos y 5 artistas públicos. En local, con `seed_demo`, había 5
  obras, 2 eventos y 1 artista.
- **Red del equipo.** Esa noche la red de este equipo perdió algunas conexiones sueltas (HTTP 000) fuera de las
  mediciones. Las 300 solicitudes medidas dieron 0 errores.

**Escrituras en local** (`escrituras/`), con PostgreSQL 16.16 en Docker y una base nueva (`migrate` y
`seed_demo --confirmar`):
- `daphne` en el puerto 8000 con `ajustes_medicion` (Argon2 y sin límites);
- `daphne` en el puerto 8001 con `ajustes_tasas` (los límites de producción);
- después, `tools/rendimiento/medir_casos.mjs`. Son los pasos de `medir_escrituras.sh`, hechos a mano porque ese script
  usa `ss` y `setsid`, que no hay en Windows.

| Caso | Solicitudes | p50 | p95 | Resultado |
|---|---|---|---|---|
| CP-003 inicio de sesión en serie | 100 | 125,2 ms | 149,9 ms | 200 |
| CP-006 inicio de sesión, concurrencia 10 | 300 | 779,2 ms | 1014,7 ms | 300 de 300 con 200 (12,8/s) |
| CP-009 fuerza bruta contra los límites de producción | 30 | — | — | 429 desde el intento 21 |
| CP-012 registro, concurrencia 5 | 100 | 416,2 ms | 563,0 ms | 100 con 201 |
| CP-013 creación de obra, concurrencia 5 | 60 | 140,3 ms | 158,9 ms | 60 con 201 |
| CP-014 puja en serie | 40 | 80,9 ms | 97,5 ms | 40 con 201; aviso por WebSocket en las 40, p95 73,0 ms |
| CP-015 checkout con entrega (1.15.0) | 40 | 66,8 ms | 101,1 ms | 40 con 201 |
| CP-015 cotización con dirección y envío | 40 | 54,9 ms | 80,7 ms | 40 con 200 |

**El checkout de `medir_casos.mjs` ya no sirve con la 1.15.0.** Manda `{}` y desde la 1.15.0 el checkout exige la forma
de entrega, así que sus 40 respuestas fueron 400 (`casos.txt`, CP-015). Ese p95 no se usa.
`escrituras/medir_checkout_entrega.py` mide el flujo de la web, en serie:
1. la obra al carrito;
2. `POST /marketplace/quote/` con la dirección y ENVIO;
3. `POST /marketplace/checkout/` con la misma entrega y el `expected_total` de la cotización.

**axe-core 4.14.1** (`axe/`) se corrió completo sobre la web publicada con la 1.15.0: WCAG 2.0 y 2.1, niveles A y AA,
en las 17 páginas públicas (las 16 de la v15 más `/terminos`) y en los dos temas, o sea 34 análisis. Dio **0
violaciones**.

## Cómo se reproduce

```
git checkout evidencias-v16
```

- **Backend, web y app:** los comandos de CLAUDE.md §5; cada archivo empieza con el comando exacto.
- **Lighthouse:** se corre `npx @lhci/cli@0.14.0 collect --config=lighthouserc.json` con las tres URL, y después
  `python3 lighthouse/resumen_publicada.py lighthouse`.
- **Lecturas:** en `lecturas/produccion.txt` y `lecturas/local.txt` están el comando y la salida.
