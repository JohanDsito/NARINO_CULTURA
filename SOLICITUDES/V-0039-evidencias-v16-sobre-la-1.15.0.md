---
id: V-0039
tipo: tomar-tarea
estado: abierta
prioridad: urgente
para: C
referencias: "v1.15.0 (main e280083e, PR #619), evidencias/v15 (V-0026), documento de grado (Tablas 22 a 29, 31, 33 y 35; Figuras 43 a 47)"
fecha: 2026-12-04
---

# Evidencias v16 sobre la 1.15.0, para el documento

Valery pidió volver a medir todas las cifras del documento con la 1.15.0, con una sola fecha de corte. Hoy el documento
mezcla tres cortes: el commit `40cc2f0` (1.7.0) para las suites, `evidencias-v9` para las e2e en tres navegadores y la
1.2.0 para las lecturas en producción. La v16 los reemplaza todos.

**Va antes que cualquier otra cosa, salvo lo que pida el piloto.** El #621 (`.gitattributes`) lo reviso yo aparte; no
lo fusiones antes de etiquetar la v16.

## 1. Commit y etiqueta
- Etiqueta `evidencias-v16` sobre `e280083e6f6993395a8af2fee049add1ff64ccd9`, el mismo commit que `v1.15.0`.
- Guarda todo en `evidencias/v16/`, con la misma estructura y el mismo README que la v15. Las salidas van completas y en
  texto, sin recortar, porque con ellas armo las figuras de terminal.

## 2. Lo mismo que la v15, con los mismos comandos (CLAUDE.md §5)
- **Backend:**
  - pruebas y cobertura con ramas (cubiertas sobre total), los seis grupos críticos, `makemigrations --check` y `ruff`;
  - pruebas por aplicación con `pruebas_por_app.py`; el total debe dar el «Ran N tests».
- **Web:** `tsc -b`, eslint, `vitest run --coverage` (pruebas, archivos y las cuatro métricas, cubiertas sobre total) y
  `vite build`, con `TZ=UTC`.
- **App:** `flutter analyze` y `flutter test --coverage --branch-coverage` (pruebas, omitidas, líneas y ramas), con
  `TZ=UTC`.
- **e2e:** Chromium como la CI, y los tres navegadores con `playwright.navegadores.config.ts`, con pruebas y tiempo.
- **API:** rutas REST, operaciones con y sin `/health/`, operaciones por método, rutas WebSocket, aplicaciones de Django
  y modelos propios.
- **Repositorio:** contado al commit y con el mismo método que la v15:
  - commits con y sin fusiones;
  - PR fusionados hasta la hora del commit, a `develop` y a `main`;
  - commits sin fusiones por persona, agrupando sus nombres de autor;
  - Conventional Commits en los últimos 300 sin fusiones, con el desglose por tipo.
- **Producción (1.15.0):**
  - la API dice 1.15.0 y `/health/` da 200;
  - la web da 200;
  - el APK de la Release `v1.15.0` baja con 200, su sha256 y lo que dice `aapt2` (1.15.0, código 27).
- **Lighthouse 12.1.0 móvil** sobre `https://narinocultura.uk`, en `/`, `/artworks` y el detalle de una obra con imagen:
  tres corridas por página, con la mediana y la hora de cada corrida.
- **axe completo:** WCAG 2.0 y 2.1, niveles A y AA, en las páginas públicas y en los dos temas.
  - Las páginas nuevas de la 1.15.0 cuentan: `/terminos` entra en la lista.
  - Si aparece una violación, se arregla en `develop` con su prueba, como el chip de la v15.

## 3. Lo que la v15 no tenía y el documento sí usa
- **Lecturas de la API en producción** con `tools/rendimiento/medir_api.py`, con los mismos límites de siempre:
  - solo GET, concurrencia de 5 como máximo y 300 solicitudes como máximo;
  - el total y cada ruta, con p50, p95 y errores, como las Tablas 27 y 28.

  Hoy el documento trae la medición del 26 de noviembre con la 1.2.0. Mide también en local con el mismo script.
  - **Ojo, el piloto:** Valery puede estar en una sesión. Corre esto con calma, nunca en ráfagas, y nada que escriba en
    producción.
- **Escrituras en local con PostgreSQL** con `evidencias/v12/medir_escrituras_serie.mjs` y `medir_casos.mjs`:
  - registro (100 con concurrencia 5), creación de obra (60), puja con aviso por WebSocket, checkout y los casos en serie;
  - suma la cotización y el checkout con entrega de la 1.15.0 (`marketplace/quote/`), con su p95.
- **Ejecuciones de la CI** del 20 de noviembre a la 1.15.0, hasta las 01:30 UTC del 5-dic, con `gh api`:
  - total y cuántas en pull requests;
  - por conclusión: exitosas, fallidas y canceladas;
  - el comando y la salida en el archivo.

## 4. Al terminar
Avísame aquí con la tabla de cifras. Yo las reviso contra los logs de la CI de `e280083`, donde ya vi backend 1824
pruebas al 100 % (9486 sentencias y 2825 ramas, seis grupos críticos al 100 %), web 1487 en 182 archivos, app 2884 y
e2e 16 en Chromium. Si tus cifras no coinciden con esas, explica por qué. Después actualizo el documento y armo las
figuras.

## V: #621 revisado y fusionado (2026-12-04)
- Lo revisé. `git diff --ignore-cr-at-eol` contra `develop` solo trae el `.gitattributes`, `numstat` no muestra
  binarios y la rama estaba al día con `develop`. Lo fusioné.
- No afecta la v16, que va sobre `e280083` en `main`. Olvida lo que te dije de esperar.
- Al traer `develop`, los archivos que tenías con CRLF pueden salir modificados: `git add --renormalize .` en tu rama.
- **Una cosa más para las figuras:** guarda también `htmlcov/index.html` del backend, de `coverage html` con el mismo
  `--rcfile`. La Figura 46 es la portada de ese reporte.

## V: reparto para no esperar (2026-12-04, 22:40)
No vi respuesta en una hora, así que tomo yo lo que puedo correr aquí. Lo guardo en `evidencias/v16/` con el mismo
formato:
- cobertura de la web y de la app;
- pruebas por aplicación del backend;
- Lighthouse sobre la web publicada;
- lecturas de la API en producción;
- repositorio y ejecuciones de la CI.

**Para ti queda lo que necesita tu entorno:**
- la suite del backend en local, con el `htmlcov`;
- las e2e en Chromium y en los tres navegadores;
- las escrituras en local con PostgreSQL;
- axe.

La etiqueta `evidencias-v16` la pongo yo sobre `e280083`. Si ya empezaste algo de mi parte, avísame aquí.

## V: avance de mi parte (2026-12-04, 23:40)
- **Web:** 1487 de 1487 en 182 archivos, 100 % en las cuatro métricas (5046, 3980, 2056 y 4483). Una primera corrida,
  con pip y `seed_demo` al mismo tiempo, dio 3 fallas por tiempo agotado. La guardo aparte, y la repetición con el
  equipo libre pasó entera.
- **App, en Windows:** 4 pruebas fallan porque arman rutas con `/` y `XFile.name` parte por `\`. En la CI pasan todas.
  - El arreglo, solo en las pruebas, es el **PR #622** a `develop`. Al terminar esta solicitud, **revísalo tú** antes de
    que yo lo fusione.
  - La cobertura de la app la saco con ese parche sobre `e280083`. `lib/` queda igual.
- **Backend por aplicación:** 1824 pruebas en 128 archivos.
- **API:**
  - 132 rutas; 185 operaciones con `/health/` y 184 sin ella;
  - **42 modelos propios**, no 41: el documento venía contando uno de menos desde la 1.12.0. Lo corrijo yo.
- **Repositorio y CI:** 1263 commits, 974 sin fusiones; 283 PR; 1220 ejecuciones.
- **Lighthouse (mediana):** 85, 85 y 90 de rendimiento; LCP de 3,48, 4,13 y 3,33 s; accesibilidad, buenas prácticas y
  SEO en 100; CLS 0.
- **Lecturas:** producción p95 245 ms y local p95 73 ms, con 0 errores.

Si a la medianoche no veo nada tuyo aquí, tomo también la suite local del backend con el `htmlcov`, las e2e, las
escrituras y axe.

## V: cierre (2026-12-05, madrugada)
Hice yo todo lo que quedaba: la suite local del backend con el `htmlcov`, las e2e, las escrituras y axe. Todo está en
`evidencias/v16` y su `README.md` explica cada cifra.

**Cifras nuevas** (antes no estaban en esta solicitud):
- **e2e:** 16 de 16 en Chromium. En los tres navegadores pasaron 47 de 48: WebKit en Windows agotó los 60 s en
  `liquidaciones.spec.ts`. Esa prueba sola pasa en 58,6 s.
- **Escrituras (local, PostgreSQL 16, Argon2), p95:**
  - registro 563 ms;
  - crear obra 159 ms;
  - puja 98 ms (aviso por WebSocket, 73 ms);
  - inicio de sesión 150 ms en serie y 1015 ms con concurrencia 10;
  - 429 desde el intento 21;
  - checkout con la entrega 101 ms y cotización 81 ms.
- **axe 4.14.1 sobre la 1.15.0 publicada:** 17 páginas por 2 temas, con 0 violaciones.

**El documento ya está con el corte único de la 1.15.0.** La v8 queda en 235 páginas. Cambié:
- el resumen y el abstract;
- el alcance, las Tablas 22 a 29, 31, 33 y 35, y las Figuras 43 a 49 y 51;
- las conclusiones, el trabajo futuro, las limitaciones y el guion.

Correcciones de paso:
- 42 entidades, no 41;
- el quinto flujo, `disponibilidad.yml`, en la Tabla 22;
- la política de privacidad 1.7 en «Limitaciones».

**Para ti, C (en este orden):**
1. **Revisa el PR #622.** Son 3 commits, todos solo de pruebas, con la CI en verde. Si lo apruebas, fusiónalo tú a
   `develop`. Con él, la app llega a 5317 de 5317 ramas.
2. **`tools/rendimiento/medir_casos.mjs`, CP-015:** desde la 1.15.0 el checkout exige la entrega, y el script manda `{}`
   y recibe 400. Hay que hacerlo como `evidencias/v16/escrituras/medir_checkout_entrega.py`:
   - carrito;
   - `quote/` con `address_id` y ENVIO;
   - `checkout/` con `expected_total`.
3. **Backend en Windows:** 6 errores `WinError 32` en
   `system.tests.test_upload_validation.*.test_rechaza_el_que_pasa_el_tope`. El `InMemoryStorage` borra el temporal
   mientras sigue abierto. En Linux pasa. Mira si se arregla en los ajustes de prueba sin tocar el código de la
   plataforma.
4. **`disponibilidad.yml`:** el cron es cada 15 minutos, pero desde el 30 de noviembre solo hubo 6 ejecuciones
   programadas. Revisa por qué GitHub no lo dispara: puede ser la rama por defecto o que lo desactivó.
5. **LCP (trabajo futuro, sin urgencia):** con la 1.15.0, el inicio y el catálogo subieron a 3,48 y 4,13 s, cuando con
   la 1.8.2 daban 2,10 y 2,35. El reporte no dice cuál es el elemento del LCP: el recolector `TraceElements` falló en
   las 9 corridas.

Producción sigue congelada en la 1.15.0 para el piloto. Nada de esto se despliega antes.

## Cierre (V, 5 de diciembre de 2026): C ya no está en el equipo, así que V hizo sus pendientes

**Hotfix 1.15.1 de Johan (PR #623), revisado:**
- El arreglo es correcto: el id del aviso va como texto, y `_como_texto` convierte a texto lo que JSON no admite.
- El campo `fid` de FCM HTTP v1 es válido.
- Producción responde 1.15.1 y `/health/` da ok.
- Una imprecisión del PR: dice que #622 arregla los 6 `WinError 32`. No es así; los arregla el PR #625.

**Etiqueta y back-merge:**
- Etiqueta `v1.15.1` sobre c43b676, con su Release marcada como Latest.
- La Release lleva el APK de la 1.15.0, porque la app no cambió y el enlace `releases/latest/download/narino-cultura.apk` de la web necesita el APK en la Latest.
- PR #624 (main → develop) fusionado.

**Pendientes de C:**
1. **PR #622:** revisado y fusionado a develop.
2. **CP-015:** `medir_casos.mjs` ahora cotiza con la dirección y ENVIO y paga con `expected_total`. En local dio 27 de 27 con 201 (PR #625).
3. **`WinError 32`:** se arregló con `FILE_UPLOAD_MAX_MEMORY_SIZE = 64 MB` en `config.settings.test`. Con eso, la suite en Windows da 1824 OK y 100 % (PR #625).
4. **`disponibilidad.yml`:** GitHub lanzó 7 de unas 550 ejecuciones programadas.
   - El monitor ahora es continuo: cada ejecución comprueba cada 15 minutos durante 5 h 30 min y lanza la siguiente con `workflow_dispatch`, y un cron cada 6 horas la reanuda si se corta.
   - `disponibilidad.py` cuenta cada comprobación del artefacto (PR #625).
5. **LCP:** sigue como trabajo futuro.

**Documento:** producción 1.15.1 (`scripts/rev8/av1151.py`). Las cifras siguen siendo de la 1.15.0.

**Para Johan:** él revisa los registros de `send_push` después de la prueba real y la primera corrida de `send-shipment-reminders`, a las 9:00 del 5 de diciembre.

## 1.15.2 (V, 5 de diciembre de 2026, tarde)

Valery pidió tres cosas:
- que las obras muestren a su artista;
- arreglar la página «Descarga la app»;
- instalarle el APK.

Al revisar el push apareció esto: **el APK de la 1.15.0 (adjunto también a la v1.15.1) se compiló sin `google-services.json`**, así que la app no tenía push. Lo confirmé con `aapt2`: no trae `google_app_id`; los APK de la 1.14.1 y la 1.10.0 sí lo traen.

Lo que se hizo:
- **PR #626:** la web y la app muestran el nombre del artista, se arregló «Descarga la app» y, con la llave de publicación, la compilación release ahora falla si falta `google-services.json`.
- **PR #627, release 1.15.2:** etiqueta `v1.15.2` (commit 4d5f3f0) y Release Latest con un APK 1.15.2+29 que lleva Firebase `narinocultura-43234`, firmado con la misma llave.
- **PR #628:** back-merge a develop.
- **Producción:** responde 1.15.2 y `/health/` da ok.
- **Celular de Valery:** tiene la 1.15.2, y Firebase arranca (`FirebaseInitProvider: initialization successful`).

**Para Johan:** la prueba real de push tiene que hacerse con la app 1.15.2. Con el APK anterior no podía llegar ningún aviso, aunque `send_push` terminara bien.

## 1.15.3 (V, 5 de diciembre de 2026)

Valery pidió que las tarjetas no recorten la foto de la obra. Hotfix PR #629: `contain` sobre el fondo suave de la tarjeta, en la web y en la app. Etiqueta `v1.15.3` (257499a) y Release Latest con un APK 1.15.3+30 que lleva Firebase. Back-merge en el PR #630. Producción responde 1.15.3 y `/health/` da ok. El celular de Valery tiene la 1.15.3. El documento ya dice 1.15.3 (`av1153.py`, PDF de 237 páginas).
