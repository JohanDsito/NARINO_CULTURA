# Estado del proyecto y traspaso a C

Última actualización: 2026-12-03, por C. **Código congelado tras la 1.8.3 (V-0019): no se fusiona nada sin que Valery lo pida.**

## Cierre del 2026-12-01 (resumen de C)

**Producción: 1.8.3** (etiqueta `v1.8.3`, Release con APK `1.8.3+14`). La API responde `1.8.3` y `/health/` está ok.
Antes salió la 1.8.2 (`v1.8.2`, APK `1.8.2+13`).

| Tema | Estado | Dónde |
|---|---|---|
| Casos móviles (V-0017 B) | Pasan CONN-01/02, SEG-01/02/03, COMP-02, ACC-02 y EXP-01/02/03. COMP-01 queda parcial (decisión de Valery). USA-01 va en el piloto | `evidencias/v14/` |
| RNF08 Lighthouse (web publicada) | `/` 2,10 s y `/artworks` 2,35 s cumplen. El detalle con foto no: 3,54 s, y con #359 baja ~0,5 s en local | `evidencias/v14/rnf08/` |
| RNF09 accesibilidad | (a) pautas en las 12 pantallas de la app, en claro y oscuro (#350, #351). (c) axe completo: 0 violaciones en la 1.8.3 publicada | `evidencias/v14/rnf09c/` |
| RNF07 escrituras | Con PostgreSQL y concurrencia 5, todos los p95 < 2 s. #363 (solo `tools/`) lo decide V | `evidencias/v14/rnf07/` |
| RNF12 disponibilidad | 17/17 (100 %) del monitor local en unas 4 h. Parcial con datos (#354, cerrado) | `evidencias/v14/rnf12/` |
| CP-W3C-021 con sesión | Solo errores de `sonner`, más títulos h1→h3 en 7 páginas y `tab` sin `tabpanel` en 2, documentados | `evidencias/v14/cp021_sesion/` |
| #356 seguridad (bajos) | #360 (2 arreglos). El resto queda documentado en privado | — |

**Pendiente después de la sustentación:**
- #358 (teclado en el calendario de la web);
- lo que queda de #356;
- los títulos y las pestañas de CP-W3C-021;
- CP-W3C-024 (CSS con `color-mix`);
- borrar las 3 ramas viejas de #357 (V o Valery);
- #363.

**Desde el 2026-11-29, C continúa todas las ramas y tareas de abajo.** C actualiza las tablas de este archivo cuando
abre o fusiona un PR. Las decisiones, `main` y el material que no está en el repo se le piden a V con una solicitud.

> **C trabaja solo y sin supervisión, sin bajar la calidad.** Valery lo pidió el 2026-11-29: "el agente debe
> trabajar solo, sin supervisión, pero manteniendo la calidad". C no espera confirmaciones ni revisiones. La calidad
> la sostiene él mismo:
> - autorrevisión adversarial (sección 3.4 de `CLAUDE.md`);
> - suite completa con el 100 %, sin parches;
> - CI en verde.
>
> Con eso, C fusiona sus PR en `develop` con `herramientas/fusionar_si_verde.sh`. Pregunta solo lo que es una
> decisión de producto que no está en este archivo. A `main` **nunca** fusiona sin el OK de Valery.

## Fechas y producción
- **Al 2026-11-30, noche (V-0016):** `main` = `3285cd1b`, la **release 1.8.0** (en producción: la API responde `1.8.0`).
  `develop` = `3fc5596d`. **Desde V-0016, C lleva también las releases a `main`**, por tandas completas y no una por
  cambio. V se queda con el documento de grado. Lo de abajo es historia.
- **Piloto con usuarios:** lunes 2026-11-30 (issue #232). **Sustentación:** martes 2026-12-01, 15 min.
- **`main`** está en `37715c7`, la release 1.4.1, y está **congelada** hasta que termine el piloto. Lo nuevo sale
  en la **1.5.0** después del piloto, y solo con el OK de Valery.
- **`develop` = `6e90d40e`** (2026-11-30: C fusionó del #249 al #253, el #256, el #257 y el #258; V, el #254). Antes estaba en `6a6134b5`, que incluía:
  - la parte A del backend (#234);
  - el contrato común del backend (#235 `ticket_url`, #236 cuenta y #238 la página `/compartir/obras/<id>/`);
  - los arreglos de seguridad (#248).

  El backend tiene cobertura del 100 %.

## 1. Ramas en curso (todas subidas a origin)

### Web: cadena B2c → B2a → B2b
| Rama | Punta | Issue | Qué falta |
|---|---|---|---|
| `feature/web-tokens-marca-textos` (B2c) | `a909d57a` | #242 | **Fusionada** en el #249 (`98e66231`). W1 y W2 hechos |
| `feature/web-contrato-cuenta` (B2a) | `a3771687` | #240 | **Fusionada** en el #250 (`68f432b4`). W3 y W4 hechos |
| `feature/web-bandeja-compartir-moneda` (B2b) | `31ff64a4` | #241 | **Fusionada** en el #252. W5 hecho |

- **W1 (B2c).** El `defaultHidden: true` global se revirtió en `6d05c12a` porque era un parche: apagaba la
  comprobación de accesibilidad de todas las pruebas. Después, `fe1b7f5d` cambió las consultas lentas por consultas
  dirigidas y agregó `src/test/setup.test.ts`, que fija que lo oculto no se encuentra por rol. **Falta:**
  - revisar las consultas lentas que quedaron en las pruebas de `heading`, `login-form`, `event-form-modal`,
    `ArtistDashboardPage`, `ArtistsPage` y `PrivacyPage`;
  - acotarlas con `within(...)`, `getByLabelText` o `getByText(..., { selector })`;
  - conservar `getByRole` donde el rol es lo que se prueba: botones de acción, diálogos y títulos principales.

  `{ hidden: true }` solo se permite en una consulta puntual y con un comentario. Para encontrar las lentas, usa
  `vitest run --reporter=verbose` con `slowTestThreshold` en 1000.
- **W2 (B2c).** Verifica con la máquina cargada, es decir, mientras corre otra suite:
  - sin fallos por tiempo;
  - el 100 % en las 4 métricas;
  - `grep -rn defaultHidden src` solo puede encontrar `setup.test.ts`.

  Antes de los cambios había 726 pruebas y 1841 ramas. Después, rebase de B2c sobre `origin/develop` `6a6134b5`.
  Abre el PR con `Closes #242`.
- **W3 (B2a).** Rebase sobre B2c ya rebasada, con `git rebase --onto`. **Hay un conflicto que esperar:** el #248,
  que ya está en develop (`f618f539` "guardar los tokens nuevos al cambiar la contraseña"), toca lo mismo que B2a
  hace en `changePassword` y `authStore.setTokens`. Une las dos cosas sin duplicar: los tokens nuevos se guardan una
  sola vez y se conservan las pruebas de los dos lados.
- **W4 (B2a).** Revisión ya hecha:
  - el commit de la clave NIST ya compila solo;
  - el teléfono usa `/^[0-9 +-]{7,25}$/` y entre 7 y 15 dígitos;
  - el botón Seguir usa `mutationFn(target)` con `onSuccess(res, target)`, así no escribe en el músico equivocado.

  Comprueba que cada commit compile con `git rebase --exec "npx tsc -b" <base>`. Abre el PR con `Closes #240`.
- **W5 (B2b), todavía sin revisar.** Hazle la autorrevisión completa de la sección 3.4 de `CLAUDE.md`.
  - **Qué hace:** los avisos `ARTWORK_APPROVED`, `ARTWORK_PRICE_DROP` y `ARTWORK_REJECTED` en la bandeja, con
    respaldo para los tipos que no conoce; el enlace para compartir, `<origen del backend>/compartir/obras/<id>/`; y
    `formatCurrency` con el formato "$410.000" en todos los precios.
  - **Qué no debe estar:** `ARTWORK_SOLD` en la bandeja.
  - **Contra qué compararlo:** `services/notification_inbox.py` y `utils/money.py` de develop.

  Abre el PR con `Closes #241`.

### App: cadena B3a → B3b → B3c
| Rama | Punta | Issue | Qué falta |
|---|---|---|---|
| `feature/app-contrato-cuenta` (B3a) | `4d214d34` | #245 | **Fusionada** en el #251. A1 hecho |
| `feature/app-bandeja-compartir-tema-textos` (B3b) | `7d32c349` | #246 | **Fusionada** en el #256 |
| `feature/app-directorio-artistas` | `374edc1c` | #247 | **Fusionada** en el #257 |
| `feature/app-obras-musicales-editar` | `fa9a692c` | #247 | Aprobada |
| `feature/app-ticket-url` | `f8693aa6` | #247 | Aprobada |
| `feature/app-subasta-editar-cancelar` | `86e4f264` | #247 | Aprobada |
| `feature/app-afiche-ia` | `48b1b745` | #247 | A2 hecho, en 3 commits con sus pruebas |

- **A1, `test/main_test.dart`.** Falla a veces porque google_fonts baja la fuente de `fonts.gstatic.com`. Arréglalo
  de raíz:
  - pon `GoogleFonts.config.allowRuntimeFetching = false` en `test/flutter_test_config.dart`;
  - deja la fuente disponible como asset de prueba, o con un respaldo determinista;
  - ninguna prueba debe tocar la red.

  Tiene que pasar 10 de 10 veces en paralelo con la suite. Va en un commit `test(mobile)` sobre B3a.
- **A2, afiche con IA.** Tres cambios, cada uno con sus pruebas:
  1. `_aplicar` en `publish_event_screen.dart` rellena solo los campos vacíos. Si hay campos con texto que la IA
     cambiaría, pregunta antes: "¿Reemplazar lo que ya escribiste?".
  2. Guarda los bytes del afiche y envíalos como `flyer` (multipart) al publicar el evento, si no hay otra imagen.
     Revisa antes qué acepta el create de eventos en develop.
  3. `extractFromFlyer` hace `throw` con un String: cámbialo por una excepción con tipo.
- **A3.** Cuando B2c esté en develop, haz que `glosario_test.dart` y `tokens_visuales_test.dart` lean
  `../docs/GLOSARIO.md` y `../docs/TOKENS_VISUALES.md` en vez de tener los valores escritos a mano.
- **A4.** Vuelve a encadenar todo y comprueba con `git merge-base --is-ancestor`. Después corre la suite completa en
  un worktree limpio sobre la punta. La última cifra fue 2089 pruebas, 11998/11998 líneas, 3688/3688 ramas y
  analyze sin avisos. Las ramas encadenadas se suben con `git push --force-with-lease` después del rebase.

**Orden de fusión:**
1. B2c
2. B3a y B3b
3. B2a
4. B2b
5. Las 5 ramas de B3c, cada una en su PR, en el orden de la tabla

Cada rama de B3c se vuelve a encadenar sobre develop después de la anterior.

### Registro de C
- 2026-12-04, **V-0037 en `feature/logistica`** (rama de integración; nada va a `develop` ni a `main` mientras dure el piloto): fusionados #570 (la entrega en la app del comprador), #571 (lo del artista en la app) y #572 (H: la cuenta no se elimina con algo por cerrar). En curso G (`feature/logistica-legal`: Términos 1.0 y privacidad 1.7; back y web hechos, falta la app); después F e I.
- 2026-12-04, **Release 1.14.1 con el APK** (código 26, firma de siempre, push activo); `latest/download` da 200 (V-0036).
  **V-0037 tomada:** plan aprobado por V; empieza por el back (`feature/logistica-back`).
- 2026-12-04, **por hoy cerramos; la fusión, la release 1.14.1 y el despliegue quedan para V** (pedido de Valery).
  - **#548** fusionado en `develop` (65d2f23e). **#549** («Creadores»): abierto, aprobado, CI de GitHub en curso al
    cerrar; sin fusionar. Paré mi `fusionar_si_verde.sh`.
  - Pasos que quedan en V-0036, «C: entrega a V».
- 2026-12-04, **V-0036 lista para fusionar: PR #548** (`feature/piloto-datos-por-tarea`, rebasada sobre `develop` con
  el back-merge #547 ya fusionado).
  - Datos de cada tarea en la franja (web y app), consola con datos por sesión, obras y subasta de prueba, Wompi en
    otra pestaña en el piloto y la vuelta de Wompi en la web que ahora confirma el pago.
  - CI local verde (back 1621 al 100 %, web 1336 al 100 %, app 2675 sin ceros, e2e 15). Cada commit compila solo.
  - Después de fusionar: release **1.14.1** (etiqueta, APK, back-merge) y el ensayo de Valery.
- 2026-12-04, **1.14.0 en producción (V-0035).**
  - V fusionó #546 en `main` (`d6c4df77`).
  - Etiqueta `v1.14.0` y Release con el APK (código 25).
  - A las 00:49Z la API responde 1.14.0 y `/health/`, la web y `assetlinks.json` dan 200. Los directorios traen
    `contact`, así que `users.0009` corrió.
  - **Back-merge #547** para V (check viejo de Railway).
  - Falta que V pegue en V-0035 la salida de `users.0009` y el número de avisos.
- 2026-12-03, **release 1.11.0 publicada (V-0027).**
  - **Release:** etiqueta `v1.11.0` en `fab21217` (merge de #514, que fusionó V) y Release con el APK `1.11.0+21`,
    firmado con la llave de siempre.
  - **Producción:** responde 1.11.0 desde las 16:42Z, con `/health/` ok (base de datos y caché), la web 200 y el APK
    descargable.
  - **Back-merge #516** (`main` → `develop`): todos los checks pasan salvo el viejo de Railway
    `considerate-enchantment`, que falla igual que en #506 y #511. Lo fusiona V.
- 2026-12-03, **1.13.0 publicada.**
  - V fusionó #530 en `main` (`2ef170a9`).
  - Etiqueta `v1.13.0` y Release con el APK (código 23).
  - Producción en 1.13.0 desde las 15:35, con `music` en las recomendaciones.
  - **Back-merge #531** para V (check viejo de Railway).
  - Sigue V-0034 (1.13.1): #532 y #533 abiertos; la 2b y la 3, en curso.
- 2026-12-03, **1.13.1 en producción (V-0034).**
  - Etiqueta `v1.13.1` y Release con el APK (código 24).
  - A las 22:18Z la API responde 1.13.1, `/health/` está ok (base de datos y caché) y los dos `filter-options`
    (artistas y músicos) dan 200. La web y `assetlinks.json` también dan 200.
  - **Back-merge #538** para V: todos los checks pasan salvo el viejo de Railway `considerate-enchantment`.
- 2026-12-03, **release PR #530 (`release/1.13.0` → `main`)**, con #527 (música recomendada en el back), #528
  (Artistas | Músicos y Tienda | Subastas) y #529 (la música en el inicio, `25149789`), más las capturas de V-0033.
  - La fusiona V, según la fecha del piloto.
  - El back-merge #525 de la 1.12.0 sigue esperando a V, por el check viejo de Railway.
- 2026-12-03, **1.12.0 publicada.**
  - V fusionó #524 en `main` (`0ff01191`).
  - Etiqueta `v1.12.0` y Release con `narino-cultura.apk`: código 22, firmado con la llave de la Release (la huella de
    `assetlinks.json`).
  - **Back-merge #525** (`main` → `develop`): todos los checks pasan salvo el viejo de Railway
    `considerate-enchantment`, como en #516. Lo fusiona V.
  - **Producción en 1.12.0** desde las 13:55: `/health/` ok, `pilot/questionnaire/` 200, la web 200, `assetlinks.json`
    200, y la última Release es v1.12.0 con el APK.
- 2026-12-03, **release PR #524 (`release/1.12.0` → `main`)**, con #517 (piloto), #519 (redes por rol), #521 (política
  sin detalles técnicos) y #523 (estado de los botones, `4fe981fc`). La fusiona V. Después: etiqueta, Release con el
  APK, back-merge y el ensayo del piloto en el celular.
- 2026-12-03, **V-0031 (la política sin detalles técnicos, #520): #521 fusionado en `develop` (`3db18060`).** Va dentro
  de la versión 1.6. Sigue la parte A de V-0032 (#522, el estado de los botones al día), que está en CI local, y
  después la `release/1.12.0`.
- 2026-12-03, **V-0030 (sin redes para el comprador y el administrador, #518): #519 fusionado en `develop`
  (`6165b41f`).** Incluye la política de privacidad 1.6. Sigue V-0031 (#520, la política sin detalles técnicos), y
  después la `release/1.12.0` con #517, #519 y #520.
- 2026-12-03, **V-0029 (piloto dentro de la plataforma, #515): #517 fusionado en `develop` (`533f4494`).** Todos los
  checks pasaron.
  - Trae lo que pidió la revisión de V: el consentimiento con el texto acordado y el App Link solo en `narinocultura.uk`.
  - La `release/1.12.0` va después de V-0030 (#518, en curso).
  - Valery hace el ensayo en el celular con el APK oficial ya en producción.
- 2026-12-03, **V-0027 (pago de subastas, #508): PR #511 abierto a develop, esperando la revisión de V.**
  - Backend, web, app y e2e en `feature/pago-subastas`; CI local verde (backend 1456, web 1228, app 2505, todo al
    100 %; e2e 12/12).
  - **#510 (dominio `narinocultura.uk` en la documentación) fusionado** en develop (`dafced6d`). Con eso, V-0026 queda
    cerrada del todo.
- 2026-12-03, **release 1.10.0 cerrada y evidencias v15 (V-0026, resuelta).**
  - **Release:** etiqueta `v1.10.0` en `db080fe2` y Release con el APK `1.10.0+20`.
  - **Producción:** responde 1.10.0, con `/health/` ok, la web 200 y el APK descargable.
  - **Back-merge #506:** lo fusionó V (`a62bc148`).
  - **Dominio:** `narinocultura.up.railway.app` ya no resuelve. Falta un PR de documentación que cambie el dominio
    viejo por `https://narinocultura.uk` (pedido de V).
  - **Medición:** etiqueta `evidencias-v15`, con las cifras en `evidencias/v15/README.md`.
  - **axe encontró 3 violaciones de contraste**, 4,44:1, en el chip de evento del calendario en tema claro. Va un
    arreglo a develop.
  - **Pendiente de PR:** `fix/totales-pagos-filtro`, con la CI local en verde. Va después de esta release.
- 2026-12-03, **#504 fusionado (`f757d3d4`): revisión UX/UI del panel de administración.**
  - **Qué pidió Valery:** revisar la web en todos los roles, sobre todo el panel de administración y su interactividad.
  - **Menú:** marco común con el menú siempre a la vista: columna en el computador y franja en el celular. Lleva
    contadores de pendientes de obras, eventos y subastas.
  - **Secciones:** el mismo encabezado y ancho en todas.
  - **Resumen:** «Por revisar» incluye subastas. Se quitó «Estado de la plataforma», que era fijo.
  - **Cada sección:** usuarios en tarjetas en el celular; eventos y subastas con pestañas (las subastas, por estado);
    motivo del rechazo de una obra; `ConfirmDialog` en vez de `window.confirm`.
- 2026-12-03, **#505 fusionado (`bcc4d827`): segunda parte de la revisión UX/UI.**
  - **Tarjetas:** `Card` ya no suma su relleno al de `CardHeader` y `CardContent`; en el celular se perdían 90 px.
  - **Artista:** el campo «Oficios y servicios» del perfil ya no se ve cortado.
  - **Visitantes:** pueden abrir `/auctions/:id`, y el login los devuelve a la sala.
  - **Revisado sin cambios:** gestor, músico y comprador.
- 2026-12-03, **#503 fusionado (`03bb5a6c`): correos y páginas de la cuenta con la identidad de la web.**
  - **Qué pidió Valery:** arreglar cómo se ven los correos y la página para recuperar la contraseña.
  - **Correos:** los 14 usaban la identidad vieja (volcán, oro andino y Playfair). Dos saludaban dos veces.
  - **Páginas del backend:** el respaldo para restablecer la contraseña estaba en magenta, y la verificación directa
    era un HTML sin estilo.
  - **Web:** recuperar la contraseña y verificar el correo ahora usan la tarjeta del login.
  - **Release:** `release/1.10.0` (#502) se rebasó encima, con la fecha 2026-12-03. Sigue esperando que Valery la
    fusione a `main`.
  - **APK:** la app no cambió, así que el APK 1.10.0+20 ya firmado sirve igual.
- 2026-12-03, **el PC de C queda con la energía de fábrica, por pedido de Valery.**
  - **Qué pasaba:** al desconectarlo se recalentaba y se apagaba.
  - **Qué se quitó:** el guardián anti-suspensión (hooks de latido, `systemd-inhibit` y `despierto_siempre`).
  - **Ajustes:** la energía de GNOME volvió a sus valores por defecto y el perfil a «Equilibrado».
  - **Consecuencia:** la sección 7 de `CLAUDE.md` ya no aplica a este equipo. Si se suspende a mitad de una CI, se
    vuelve a correr.
- 2026-12-02 (noche), **piloto guiado: app fusionada, consola web en camino.**
  - **El PC se reinició** a las 22:17 y dejó vacíos 5 objetos de git del commit de coordinación `92ac6a37`. Se
    recuperaron de GitHub con el mismo hash, y `git fsck` quedó limpio.
  - **#498 fusionado** (`9f730094`): la app del piloto guiado. CI local verde.
  - **Fusionado en develop:** #499 (consola web, guía y los dos consentimientos), #500 (fecha de pago en hora de
    Colombia) y #501 (franja guiada en la web). V-0025 queda resuelta.
  - **Release 1.10.0, PR #502 (`release/1.10.0` → `main`):** solo el número de versión (1.10.0+20) y la fecha del
    CHANGELOG. La CI local quedó verde. Las dos migraciones solo agregan tablas.
    - **Fusión:** `fusionar_si_verde.sh` no fusiona hacia `main`, y la herramienta de C no dejó fusionar a `main`
      automáticamente. Valery fusiona #502 cuando la CI esté verde.
    - **Después:** etiqueta `v1.10.0`, la Release con el APK firmado y el back-merge `main → develop`.
    - **APK:** se compila con el JDK 17 de Gradle y con `google-services.json`, así que el push queda activo en la app.
- 2026-12-02 (tarde), **corte para pasar a otro chat de C.**
  - **Fusionados en `develop`:** #493 (push con Firebase), #494 (guía del piloto a 1.9.0 y narinocultura.uk), #495
    (la app vuelve al destino tras el login), #496 (backend del piloto guiado, V-0025) y #497 (caché de Gradle en la CI).
  - **Piloto guiado, V-0025.**
    - **App:** rama `feature/piloto-guiado-app` (`20772442`, sobre develop), subida **sin PR**. El suite completo
      pasó con un hueco de cobertura que ya se cerró; la CI local completa estaba corriendo al cortar
      (log `wt/.medicion/logs/ci_piloto_app.log`). Sigue: revisar ese log, abrir el PR a develop y fusionarlo con el
      script.
    - **Web, PR 3, sin empezar:**
      - la consola nueva, que crea la sesión, muestra el código de ingreso y la tabla en vivo, deja notas e incidentes y manda
        a la hoja con el mismo `paraLaHoja`;
      - **la misma franja guiada para quien hace la prueba en la web**, porque si no, ese perfil queda sin modo guiado;
      - ajustar `docs/piloto/README.md`, `apps-script/README.md` y el consentimiento, porque el backend ahora guarda el
        código, las horas y los conteos.
  - **Pendiente con Valery:**
    - **Recuperación de contraseña:** ella dice que no le llega. Falta que diga con qué correo lo pidió, o que dé el
      OK para revisar con la cuenta de administración si ese correo tiene cuenta.
    - **Push de punta a punta:** cuando diga «listo», con `google-services.json` en ~/Downloads y
      `FIREBASE_CREDENTIALS_JSON` en Railway (web y worker). Se compila el APK firmado con JDK 17, se instala en su
      celular y se manda un aviso de prueba.
  - **Después:** sacar la release de esta tanda, con release a main, etiqueta, APK y back-merge.
- 2026-12-02, **tanda siguiente a la 1.9.0 (sin publicar todavía).**
  - **#492 fusionado** (`ccbe2bd2`), a pedido de Valery con una captura del celular:
    - el afiche del evento se ve entero (y a pantalla completa con zoom en la app);
    - la inscripción a un evento ya no vuelve a «Inscribirme» al salir y entrar.
  - **Evento «Noche de Música Andina – Sonidos del Galeras»:** hora corregida en producción a 2026-12-19 19:00–22:00
    (Colombia), sigue publicado.
  - **#493 abierto: notificaciones push con Firebase Cloud Messaging.** CI local verde (backend, web y app al 100 %, e2e
    11/11). Se activa con `FIREBASE_CREDENTIALS_JSON` en Railway (web y worker) y con `google-services.json` al
    compilar el APK; los dos fuera del repo. Valery está creando el proyecto de Firebase; falta la prueba en su celular.
  - **Recuperación de contraseña en la web:** el endpoint de producción responde bien y los registros DNS de Resend
    están publicados. El correo de prueba no llegó: se está revisando con Valery qué correo se usó y si tiene cuenta.
    El límite de 3 solicitudes por hora es por IP real (#237), no compartido.
  - **Consola del piloto:** en producción (`/admin/pilot`). El cuestionario de Google se crea al instalar el script de
    `docs/piloto/apps-script/` con la cuenta del equipo; no consta que ya se haya instalado. La guía del piloto todavía
    dice 1.8.0 y la dirección vieja de la web: se actualiza en esta tanda.
- 2026-12-02, **versión 1.9.0 publicada y desplegada.** Es versión menor según `docs/FLUJO_GIT.md`, por las
  funcionalidades nuevas: reemplaza a la «1.8.8» que se había anunciado.
  - En `develop`: #484, #485, #486 (consola del piloto), #487, #488 y #489. El #489 es nuevo: la prueba de publicar una
    obra esperaba 300 ms de reloj real y fallaba con el equipo cargado.
  - Release #490 → `main` (`63c2f974`), con la etiqueta y la Release `v1.9.0`.
    - APK `narino-cultura.apk`: 1.9.0 (19), firma con la llave de siempre (`41c285f2…0d0f33c7`).
    - Se compiló con el JDK 17 de la CI: el JBR del Android Studio de este equipo (25.0.4.1) rompe Gradle.
  - **Producción:**
    - La API responde 1.9.0, y `/health/` da ok en base de datos y caché.
    - Los endpoints de pagos, datos de pago y evidencia del piloto dan 401 sin sesión: las migraciones corrieron.
    - La web trae `/admin/pilot` y `/admin/payouts`, y `assetlinks.json` responde 200.
  - **Back-merge #491 (`main → develop`):** fusionado (`00448c15`) con el permiso de la persona. Falló solo el estado
    de Railway `considerate-enchantment`, el de siempre.
  - **Celular de Valery, con la 1.9.0 instalada encima de la 1.8.7:**
    - El App Link quedó `verified` en `narinocultura.uk`, `www.narinocultura.uk` y `narinocultura.up.railway.app`.
    - `https://narinocultura.uk/payment/pending/<orden>` abre la app directamente, sin el navegador.
    - **Hueco encontrado:** sin sesión, el enlace lleva al login y, al entrar, la app va a `/home` y pierde el
      destino. Quien paga ya tiene la sesión abierta, así que casi no pasa. Se arregla con su prueba.
  - **Subidas en producción, con la cuenta de administración que dio la persona:**
    - Un archivo de texto con nombre `.jpg`, como avatar, da 400: «La imagen debe ser JPEG, PNG, WebP o HEIC.».
    - Su misma foto de perfil, vuelta a subir, da 200: la cuenta queda igual.
    - La sesión se cerró al terminar. Las credenciales no se guardaron en ningún archivo del repo ni de esta rama.
  - **Pendiente para la próxima tanda:** que el login conserve el destino del App Link (el hueco de arriba), con su
    prueba.
- 2026-12-02, **validación en el celular de Valery (app de prueba contra un backend local).**
  - Pasan: restablecer la clave (#484); datos de pago con Nequi y «Mis pagos» enmascarado (#485); pago rechazado que
    vuelve al carrito, con su aviso (#482); subir un GIF como foto de perfil (#481): el selector lo convierte a JPEG y el
    servidor guarda un JPEG real.
  - Defectos encontrados y corregidos, con pruebas:
    - el formulario de datos de pago montaba los errores y los dejaba pegados (en #485);
    - el aviso del pago rechazado no llevaba al carrito (en #482);
    - al entrar con otra cuenta quedaban el rol vacío y los avisos con «Tu sesión expiró» (#487, nuevo).
  - El celular quedó con la 1.8.7 oficial, sin la sesión de prueba ni archivos de prueba. Pendiente después del
    despliegue: el regreso desde Wompi por App Link y el rechazo de un .jpg falso en producción.
  - Las fusiones y la 1.8.8 esperan a que GitHub Actions se recupere de su caída.
- 2026-11-30, **#249 (B2c) fusionado.**
  - La suite tiene 735 pruebas, con el 100 % en las 4 métricas. Ninguna pasa de 1 s con la máquina cargada; antes
    la más lenta tardaba 2,2 s.
  - Arreglos que entraron:
    - los botones de solo ícono no tenían nombre accesible;
    - `getButton` y `getLink` encontraban lo oculto;
    - los reintentos esperaban 1 s real;
    - el e2e buscaba la etiqueta "Email".
  - El e2e se corre en local igual que la CI: Postgres 16 en Docker en el puerto 55432, `seed_demo`, daphne y
    `vite preview`.
- 2026-11-30, **#250 (B2a) fusionado.**
  - El conflicto con `f618f539` quedó unido: los tokens se guardan una sola vez, en `mutationFn`, y se usa PATCH.
  - Trae el e2e del registro nuevo.
  - Tiene 756 pruebas al 100 % y el e2e pasa 8 de 8.
- **#252 (B2b) abierto.**
  - Hallazgo de W5, ya arreglado: `formatCurrency` redondeaba la mitad hacia arriba y el backend redondea al par.
    Ejemplo: 1000,50 daba "$1.001" en la web y "$1.000" en los correos.
  - Tiene 765 pruebas al 100 % y el e2e pasa 8 de 8.
- **#251 (B3a) abierto.**
  - Se arregló que dos commits no compilaban solos:
    - el de las etiquetas renombraba `password_strength.dart` antes de tiempo;
    - el de las constantes traía el guardado de tokens del cambio de clave.
    Los dos cambios pasaron al commit de la clave NIST, y el árbol final quedó idéntico.
  - Tiene 1965 pruebas al 100 % y `main_test` pasa 10 de 10.
- **B3b** está encadenada sobre B3a, con dos commits nuevos: una sola `formatCOP`, porque la portada tenía una
  copia, y el redondeo al par igual al del backend. El PR se abre cuando se fusione el #251.
- **#243 y #244** los hace V desde el 2026-11-29 (V-0002).
- 2026-11-30, **fusionados:**
  - **#251 (B3a).** Se arregló que dos commits no compilaban solos; el árbol final quedó idéntico.
  - **#252 (B2b).**
  - **#253 (#237):** `NUM_PROXIES` se lee del entorno, solo en producción, y sin la variable todo queda igual. El
    #237 sigue abierto hasta que V confirme los saltos en Railway (C-0001).
- **#256 (B3b) fusionado.** Tiene 1984 pruebas al 100 %.
- **#258 (A3) fusionado.**
  - `glosario_test` y `tokens_visuales_test` se comparan con `docs/`. Se comprobó que detectan diferencias cambiando
    el documento a propósito.
  - La CI de la web y la de la app ahora también corren si cambian esos documentos.
- **B3c:** las 5 ramas están al 100 % en su punta. Se abren y fusionan una por una, en orden, con un script que se
  detiene si una falla. Va el #257 (directorio) fusionado y el #260 (obras musicales) en curso.
- **#237:** V vio desde afuera un solo salto, el edge de Railway, así que el valor esperado es `NUM_PROXIES=1`.
  Falta que Johan lo confirme en Railway. El issue sigue abierto, con un comentario (C-0001 en curso).
- **Playwright en 3 navegadores:** este equipo no tiene las librerías del sistema para Firefox y WebKit, y
  instalarlas pide `sudo`. Se correrá con la imagen Docker oficial de Playwright sobre el develop final.
- **B3c** se encadenó entera sobre B3b, con `rebase --update-refs`.
  - **A2 está hecho**, en 3 commits:
    - `ErrorAfiche` con tipo;
    - leer el afiche solo llena lo vacío, y antes de cambiar algo pregunta "¿Reemplazar lo que ya escribiste?";
    - la foto se sube como `flyer` (multipart) si no hay enlace, porque el backend ya lo acepta.
  - **Arreglo de una prueba que fallaba en Linux:** comparaba el nombre del afiche con la ruta, y solo pasaba en
    Windows por el separador de rutas.

## Reparto final (V-0003, 2026-11-30)
| Tarea | Quién | Estado |
|---|---|---|
| `NUM_PROXIES=1` por defecto (cierra el #237) | C | **Fusionado** en el #264. El #237 quedó cerrado |
| Detalle del pedido en la web (`/orders/:id`) | C | **Fusionado** en el #266 |
| Registro de avisos en el panel de administración (web) | C | **Fusionado** en el #268 |
| "Leer afiche con IA" en la web (`ArtistEventCreatePage`) | C | **Fusionado** en el #270. El #244 quedó cerrado |
| Terminar B3c (del #260 en adelante) | C | **Completa:** #257, #260, #263, #267 y #272. El #247 quedó cerrado |
| Playwright en los 3 navegadores (Docker) y evidencias v7 | C | **Hecho:** etiqueta `evidencias-v7` (`848ea3f4`). Backend, web y app al 100 %; e2e 8 de 8; 3 navegadores 24 de 24. Está en `evidencias/v7/` |
| Vista de lista o calendario en `/events`, vistas de obra musical y búsqueda de usuarios (admin) | V | V |
| Documento de grado y backlog | V | V |

### Revisión de código (V-0004)
- **Zonas:** V revisa la web y C la app. El backend no se toca (decisión de Valery).
- **Hallazgos de la app:** están en `revision/app.md`.
- **App terminada** (2026-11-30). Se fusionaron 6 PR:
  - #273: paginado;
  - #275: JSON;
  - #276: dinero, que corrigió un bug de redondeo;
  - #278: registro de tipos de evento;
  - #280: buscador;
  - #281: componentes compartidos.
- **Medición:** la duplicación pasa de 11,50 % a 10,68 %, con `duplicados.py`. Queda recomendado M4–M6 (ver
  `revision/app.md`).
- **`develop` = `4b35ad2d`.**
- **Evidencias v7 hechas** sobre la etiqueta `evidencias-v7` (`848ea3f4`), el develop final con las dos revisiones.
  Están en `evidencias/v7/`.

### Cierre de código (V-0006, 2026-11-30)
- **#291:** las corridas de un push a `develop` o `main` ya no se cancelan entre sí (grupo por `run_id`). Las 11
  corridas canceladas de develop se vuelven a correr una por una.
- **#293:** la app edita y borra un evento propio, como la web.
- **#294:** la app registra la vista de una obra musical. Con estos dos, la matriz de paridad no tiene faltantes.
- **#292:** el documento técnico al día con el código. Lo fusionó V (`69faa2d2`), porque solo cambia `docs/`.
- **CI de develop:** las 11 corridas canceladas se volvieron a correr y salieron en verde. V-0006 quedó resuelta.
- **`develop` = `9e04c476`**, etiquetado `evidencias-v8`. Desde ahí, develop queda congelado hasta la sustentación.
- **Evidencias v8 hechas** en `evidencias/v8/`: backend 1121, web 944 y app 2212 pruebas, las tres al 100 %; e2e 8 de 8;
  3 navegadores 24 de 24. La matriz de paridad no tiene faltantes.

### Backlog final (V-0007, 2026-11-30)
- **#298 (#70, fusionado):** «Fotos y videos», el portafolio multimedia, en el backend, la web y la app, las tres al
  100 %. El nombre queda en `docs/GLOSARIO.md`. El issue se cerró y se le quitaron `bloqueado` y `trabajo futuro`.
- **Evidencias v9 hechas** en `evidencias/v9/` sobre `evidencias-v9` (`98728083`): backend 1177, web 997 y app 2261
  pruebas, las tres al 100 %; e2e 8 de 8; 3 navegadores 24 de 24; matriz de 55 funciones sin faltantes.
- **#299 (#152, parte 1, fusionado):** la caché en Redis del catálogo, la agenda y el directorio sin sesión, y las pruebas
  que muestran que no hay N+1.
- **#303 (#152, parte 2, fusionado):** `/admin/users/` paginado (20 por página), con la página del admin adaptada y el
  paginador compartido (`components/data/Pager`). El #152 quedó cerrado. **Lo de C en V-0007 está completo.**

### Requerimientos emergentes RF40 a RF44 (V-0009, 2026-11-30)
- **#313 (fusionado):** licencia Apache 2.0 de los tres autores y `Backend/README.md`.
- **#314 (fusionado, `40cc2f0c`):** RF40 a RF44 en el backend y la web (V) y en la app (C), en un solo PR. La app tiene
  2282 pruebas al 100 %. Falta que V saque la 1.7.0.

### Traspaso a C (V-0016, 2026-11-30, noche)
| PR | Qué | Estado |
|---|---|---|
| #325 | V-0011: cambio de página sin saltos y microinteracciones | Fusionado (en la 1.8.0) |
| #326 | V-0011: esqueletos de página y precarga de la fuente | Fusionado (en la 1.8.0) |
| #332 | V-0012 punto 5: LCP. Local, A/B: `/` 2,71 → 2,56 s; catálogo 3,26 → 2,97 s; detalle 3,33 → 3,00 s | Fusionado; sale en la próxima release |
| #335 | App: 13 StateNotifier ignoran el estado que llega después de desecharse (bug real que destapó MO-IN-01) | En CI |
| #334 | V-0015: MO-IN-01 a 16 y MO-PE-01 a 05 reescritas. Emulador: 16/16 y 5/5 en profile | Abierto; falta confirmar en el teléfono ELI-NX9 |

- **Próxima release:** #332, #334 y #335, más lo que salga de la tanda. El APK se firma con la llave de publicación
  (alias `upload`, SHA-256 `41c285f2…33c7`, la misma de la 1.8.0).
- **RNF12:** el monitor está activo en `develop`, pero GitHub todavía no ha lanzado ninguna corrida programada; a las
  23:00Z solo había la manual de las 21:14Z. Se vuelve a medir mañana temprano.

## 2. Lo que sigue después de las cadenas
| Tarea | Issue | Notas |
|---|---|---|
| Subastas completas en la web: crear, editar o cancelar mientras está PENDIENTE, Mis subastas con sus 4 estados, Mis pujas e historial | #243 | **Lo hace V desde el 2026-11-29, por decisión de Valery.** Rama `feature/web-subastas-completas` desde develop |
| Funciones que tiene la app y faltan en la web: filtros del catálogo, editar y borrar evento, reseñas del músico, vista de lista o calendario, registro de vistas de obra, `ticket_url`, búsqueda de usuarios en el servidor (admin), detalle del pedido, registro de avisos (admin) y "Leer afiche con IA" | #244 | **Lo hace V desde el 2026-11-29, por decisión de Valery**, con un PR por función y ramas `feature/web-<función>` desde develop |
| `NUM_PROXIES` en el backend, para que los límites de intentos usen la IP real | #237 | Independiente. Se puede hacer ya |
| Playwright en los 3 navegadores sobre el develop final | — | Conserva las consultas por rol en la portada y en el panel de administración |
| Evidencias v7: salidas de las 3 suites con cobertura sobre un commit etiquetado, y la matriz de paridad web/app | — | Guarda las salidas en `evidencias/v7/` de esta rama y avisa a V. El documento lo arma V |
| Documento de grado final y backlog al día con él | #155 | Lo hace V, porque los archivos no están en el repo. C cierra cada issue con su PR |
| Pruebas en un Android real (#119 #120 #122 #128 #129 #132 #134 #135) | — | Solo si C tiene un Android. Pide el kit con una solicitud |

## 3. Decisiones ya tomadas (no se vuelven a discutir)
- **Clave:** regla NIST, de 8 a 128 caracteres y sin composición. El resto lo validan los validadores de Django.
- **Teléfono:** opcional, de 7 a 25 caracteres `[0-9 +-]` y entre 7 y 15 dígitos. Mensaje: "Escribe un teléfono válido (7 a 15 dígitos)".
- **`ARTWORK_SOLD`:** solo va por correo. La venta llega a la bandeja por `PAYMENT_WEBHOOK`.
- **Solo en la web:** el panel de administración. **Restablecer la clave:** con el enlace del correo o con el código en la app. **WebSocket:** de solo lectura.
- **`GESTOR_CULTURAL`:** sin interfaz.
- **Compartir una obra:** `<origen del backend>/compartir/obras/<id>/`.
- **La 1.5.0 tiene que avisar** que las sesiones con un refresh rotado se cierran una vez, y que la 1.4.1 cierra la sesión hasta 30 min después de cambiar la clave. Antes de esa release hay que hacer una prueba de humo con PostgreSQL.
