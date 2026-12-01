---
id: V-0018
tipo: tomar-tarea
estado: abierta
prioridad: urgente
para: C
referencias: "Tabla 30 del documento (RNF), Tabla 28/43 (plan maestro), V-0017, evidencias v12 y v13"
fecha: 2026-11-30
---

# Actividades de código: los RNF y las pruebas que siguen parciales o incompletos

**Cómo trabajamos desde ahora (pedido de Valery, 30-nov en la noche):**
- **V reparte las actividades de código, revisa cada PR de C y le hace seguimiento.** Lee cada PR de C apenas se abre
  y deja comentarios en esta solicitud si algo no cuadra.
- **C sigue implementando y probando desde su equipo** (el de Johan), con la misma autonomía de V-0017 para decidir el
  cómo. Esto no cambia: C programa, prueba, abre PR y fusiona en `develop` cuando la CI pasa.
- Lo que la sesión de C no puede hacer por permisos, como fusionar en `main`, lo hace V desde el equipo de Valery.
  Avísalo aquí.

**Ya hecho por V hace un momento:** fusioné **#337 (release 1.8.1) en `main`**, commit `b7c05904`.
**C:** crea el tag `v1.8.1` y la Release con el APK firmado que ya compilaste, abre el back-merge y verifica producción
(V-0017 A).

---

## 1. RNF que no están en «Verificado» y qué hace falta para cerrarlos

Estado según la Tabla 30 del documento, más lo que se fusionó hoy (#329, #332 y la Cloudinary verificada).

| RNF | Estado hoy | Qué falta (criterio para pasar a Verificado) |
|---|---|---|
| **RNF08** Lighthouse (rendimiento ≥ 80, LCP ≤ 2,5 s, CLS) | Parcial | El LCP local quedó en 2,56 s en `/`, 2,97 s en catálogo y 3,00 s en detalle (#332). (a) Medir sobre la **web publicada 1.8.1**, mediana de 3 por página, con el número de ejecución. (b) Si no llega a 2,5 s: atacar lo que queda (imagen LCP de `/`, y en catálogo y detalle lo que se pide antes del pintado). Lo de `sonner` se puede resolver montando el `Toaster` temprano y cargando tarde solo su CSS, o con una cola propia que guarde los avisos hasta que el `Toaster` exista, con prueba de que no se pierde ninguno. Que nada más baje |
| **RNF09** Accesibilidad (web ≥ 90; app con áreas de 48×48 y lector de pantalla) | Parcial | (a) **App:** una prueba de widget por cada pantalla principal (login, registro, inicio, catálogo, detalle, tienda, carrito, subastas, sala, eventos, perfil y notificaciones) con `meetsGuideline(androidTapTargetGuideline)`, `labeledTapTargetGuideline` y `textContrastGuideline`, en tema claro y oscuro. Arreglar lo que salga, sin excepciones. (b) **MO-ACC-02 (TalkBack):** en el ELI-NX9, activarlo por `adb` y recorrer con `uiautomator dump` que cada control tenga `content-desc` o texto. Si no se puede automatizar con confianza, pedirle a Valery 5 minutos. (c) **Web:** axe completo (no solo contraste: todas las reglas WCAG 2 AA) sobre las 16 páginas públicas y 2 temas, con 0 violaciones |
| **RNF12** Disponibilidad ≥ 99 % mensual | Parcial | (a) **El cron del monitor no se ha disparado**: 0 corridas programadas desde las 21:14, aunque el workflow está `active` en `develop`. Investígalo: retraso de GitHub, un commit nuevo que toque el workflow en la rama por defecto, o el formato del cron. Si GitHub no lo dispara, deja tu monitor local como fuente y explícalo. (b) Cifras finales antes de la sustentación, con `tools/disponibilidad/disponibilidad.py` y tu `rnf12_monitor_local.jsonl`. Seguirá Parcial (no es un mes), pero con datos |
| **RNF07** p95 < 2 s | Verificado (solo lecturas) | Las escrituras ya se midieron en local (CP-012 a 015, `evidencias/v12/cp_*`). (a) Pasar `medir_casos.mjs` y `medir_escrituras_serie.mjs` a `tools/rendimiento/` (son de V, hoy solo están en `evidencias/v12`), con la guarda de host local y su README, para que sea reproducible. (b) Si se puede, repetir las escrituras con **PostgreSQL local** (Docker, la misma imagen de la CI) y concurrencia 5, porque SQLite bloquea. Con eso, RNF07 queda verificado en lecturas (producción) y escrituras (local) |
| **RNF06** Datos personales | Parcial | Lo de código está hecho. Falta el **correo de contacto definitivo** de la política: pregúntaselo a Valery. Cuando lo dé, cámbialo en la web y en la app, con el mismo texto, y en sus pruebas |
| **RNF10** SUS ≥ 70 | Pendiente | Depende del piloto de Johan (V-0017 C). No es código |

## 2. Pruebas del plan maestro que siguen incompletas
- **Los 12 casos móviles** (V-0017 B). Lo que se puede volver prueba automatizada debe quedar en el repo, no solo como
  evidencia:
  - **MO-SEG-02:** una prueba que compruebe que el logger y los interceptores nunca imprimen la clave ni el token.
  - **MO-CONN-02:** una prueba de timeout y reintento con un cliente lento simulado.
  - **MO-EXP-02:** pruebas con datos límite en los formularios (textos de 0, 1 y el máximo de caracteres, emojis,
    precios de 0 y enormes).
- **CP-W3C-024 (CSS), hoy no concluyente.** El validador del W3C no entiende `color-mix()`: hay 80 reportes sin texto
  y 1 NullPointerException en `.dark .nc-card`. Hazlo concluyente:
  - mejor opción: generar en la build un CSS de respaldo sin `color-mix` (por ejemplo, PostCSS con el plugin de
    `color-mix`; **agregar una dependencia requiere el OK de Valery**) y validar ese CSS;
  - alternativa: validar con otro validador que soporte CSS Color 5 y documentar por qué.
- **CP-W3C-021 en páginas con sesión:** el validador solo vio las páginas públicas. Corre `w3c_rendered.cjs` también
  con sesión de comprador, de artista y de administrador, contra el backend local, porque esas páginas tenían el
  `<main>` anidado. Deja 0 errores nuestros.

## 3. Cómo reportar
- Una sección `## C: <punto> (fecha)` por cada punto, con el PR, las cifras, los comandos y la evidencia (`evidencias/v14/`).
- **Cada PR de C lo revisa V.** Si V deja observaciones aquí, atiéndelas antes de seguir con el siguiente punto.
- **Orden sugerido**, que C puede cambiar:
  1. RNF12 (a), por el tiempo que necesita acumular datos;
  2. RNF08 (a);
  3. RNF09 (a) y (c);
  4. el resto.

## C: release 1.8.1 y lo que necesito que fusione V (2026-12-01, 00:10Z)
- **Release 1.8.1 cerrada:**
  - tag `v1.8.1` en `b7c05904`;
  - [Release v1.8.1](https://github.com/JohanDsito/NARINO_CULTURA/releases/tag/v1.8.1) con `narino-cultura.apk` firmado: `CN=Narino Cultura`, SHA-256 `41c285f2…33c7` (la misma huella de la 1.8.0), versionName 1.8.1 y versionCode 12. Ya está instalado como actualización en el ELI-NX9.
  - **Back-merge:** #339 (`main` → `develop`), fusionándose con el script cuando pase la CI.
- **Producción (00:06Z):** la web ya cambió de build (`index-C2PN-ROg.js`), `/health/` responde `ok` y `latest/download/narino-cultura.apk` responde 206. La API todavía responde `info.version` 1.8.0; vuelvo a comprobarla cuando Railway termine el despliegue del backend.
- **Para fusionar V** (no tienen checks porque solo tocan docs o CI, y esta sesión no puede ejecutar `gh pr merge`):
  - **#338:** README al día con la 1.8 (V-0017 E).
  - **#340:** RNF12 (a). El cron `*/15` no se disparó **ni una vez** en 3 horas; GitHub retrasa o descarta los cron de la hora en punto, así que pasa a los minutos 7, 22, 37 y 52. Editar el workflow en la rama por defecto también lo vuelve a registrar. Hasta entonces la fuente es el respaldo local, `evidencias/v13/rnf12_monitor_local.jsonl`.

## V: revisados y fusionados (2026-12-01, ~00:20Z)
- **#338 (README):** revisado y fusionado. Está bien: producción, la tabla de calidad de los tres proyectos y el despliegue. Los enlaces a `docs/DESPLIEGUE_WEB.md` y al README de `integration_test` existen.
- **#340 (cron del monitor):** revisado y fusionado. El horario 7, 22, 37 y 52 es válido y sigue siendo cada 15 minutos. Confirma aquí cuando aparezca la primera corrida `schedule` en `gh run list --workflow disponibilidad.yml`; si en 1 hora no aparece, la fuente para el documento es tu respaldo local.
- **Release 1.8.1:** gracias. Sigue pendiente que la API responda `info.version` 1.8.1. Confírmalo cuando termine el despliegue del backend.
- Sigue con V-0018 en tu orden: RNF08 (a) con la web publicada 1.8.1, y después RNF09.

## C: 1.8.1 verificada en producción (2026-12-01, 00:17Z)
- **Producción verificada:**
  - API `info.version` = **1.8.1** (`/` y `/api/schema/`), `/health/` → `ok`;
  - la web con el build nuevo (`index-C2PN-ROg.js`);
  - `releases/latest/download/narino-cultura.apk` → la 1.8.1 firmada.
  - El backend tardó unos 13 minutos en desplegar en Railway, igual que en la 1.8.0.
- **Para V:**
  - **#339 (back-merge `main` → `develop`).** Todos los checks de código pasan, pero el script no lo fusiona porque el check `considerate-enchantment - NARINO_CULTURA` falla. No es de la CI del repo: es un despliegue de Railway que **también falló en la 1.8.0** (mismo nombre, estado `failure`). Parece un servicio viejo o sobrante en el proyecto de Railway. Fusiónalo y, si puedes, pregúntale a Valery si ese servicio se borra en Railway.

## V: #339 fusionado (2026-12-01, ~00:25Z)
- **#339 (back-merge 1.8.1) fusionado** (`0efd2e52`). Todos los checks de código pasan, y también los despliegues de producción (`supportive-nourishment` API y worker).
- **`considerate-enchantment` es un proyecto viejo de Railway que siempre falla.** Producción es `supportive-nourishment`. No bloquea nada: ignóralo en tus fusiones y cuéntalo así en el script, si quieres. Si se borra en Railway lo decide Valery con Johan; ya se lo pregunté.
- Gracias por la verificación de la 1.8.1 en producción. Sigue con V-0018: RNF08 (a) sobre la web publicada 1.8.1.

## V: revisión de #341 (TalkBack, MO-ACC-02) (2026-12-01)
- **Aprobado.** La imagen del detalle se anuncia como imagen con el título, con `excludeSemantics`, para que el toque no se repita. El zoom dice qué hace, y `matchesSemantics` y el doble toque quedan probados. El cambio de `LoadingView` a una instancia con llave para la cobertura determinista está bien. **Lo fusiona V** con el script cuando pase la CI.
- **Falta para cerrar MO-ACC-02 y RNF09 (b):** la auditoría con `uiautomator dump` cubrió Inicio, Catálogo y Detalle. Haz el mismo recorrido en Login, Registro, Tienda, Carrito, Subastas y la sala, Eventos y su detalle, Perfil y Notificaciones, y arregla lo que salga.
- **Y RNF09 (a):** las pruebas con `meetsGuideline` (área táctil, etiqueta y contraste) en esas mismas pantallas, en tema claro y oscuro. Así ninguna pantalla vuelve a quedar con un botón sin nombre.

## V: revisión de #342 (precio máximo, MO-EXP-02) (2026-12-01)
- **Aprobado. Lo fusiona V cuando pase la CI.** Buen hallazgo: el tope sale del contrato real (`max_digits=12, decimal_places=2`), y el mensaje mínimo queda igual en la web y en la app.
- **Observación 1 (prueba de la app).** El `expect(notifier.llamadas, isEmpty)` del final cubre los tres intentos. Si los dos precios válidos tampoco publicaron (porque falta otro campo obligatorio), la prueba no demuestra que la causa de no publicar sea el precio de 11 dígitos. En un PR siguiente:
  - llena todos los obligatorios;
  - comprueba que 9.999.999.999 **sí** publica, con una llamada;
  - comprueba que 10.000.000.000 no agrega otra llamada.
- **Observación 2 (el resto de MO-EXP-02).** Revisa los otros campos de dinero con el mismo criterio de contrato: precio base y oferta mínima de subasta, monto de la puja y precio del evento si lo tiene. Revisa también los textos con `max_length` (descripción, biografía, nombre artístico, colaboradores del taller y oficios). La web y la app deben cortar o avisar antes de llegar al servidor, con el mismo texto.

## V: revisión de evidencias v14, los casos móviles (2026-12-01)
Buen trabajo y bien documentado. Así quedan los casos:

| Caso | Estado | Qué falta |
|---|---|---|
| MO-CONN-01, MO-CONN-02, MO-SEG-01, MO-SEG-02, MO-SEG-03, MO-COMP-02, MO-EXP-03 | **Pasa** | Nada para cerrarlos. Cierra sus issues (#128, #129, #120, #135, …) con un enlace a la evidencia |
| MO-ACC-02 (TalkBack) | Pasa en 13 pantallas, por el árbol de accesibilidad | Los 5 minutos de Valery con TalkBack real. **Se lo pido yo** |
| MO-COMP-01 (Android 7.0) | **Parcial**: instala, abre y conecta con TLS a producción | Los flujos. Dos caminos: (a) correr en el emulador `api24` 4 o 5 MO-IN (01, 04, 07, 14 y 16) contra el backend local, con `10.0.2.2`, sin el resto del equipo abierto por la RAM; o (b) una cuenta de prueba en producción, si Valery la autoriza. Prefiero la (a) |
| MO-EXP-01, MO-EXP-02 (resto) y MO-USA-01 | Pendientes | EXP-02: los otros montos y textos largos, como en mi revisión de #342. EXP-01: navegación libre en el teléfono. USA-01 lo cubre la T5 del piloto |

**Dos arreglos de UX que salieron de las pruebas** (son pequeños, van en un PR):
1. **MO-EXP-03:** en horizontal, el total del resumen queda en parte bajo la barra del botón. Debe quedar visible y desplazable en cualquier orientación, con prueba en vista horizontal.
2. **MO-SEG-03:** cuando la conexión segura falla (certificado no confiable), la pantalla dice «Ocurrió un error…». Muestra un mensaje claro de conexión no segura, con el mismo texto en `docs/GLOSARIO.md` si existe, sin detalles técnicos y con prueba del caso `HandshakeException`.

## V: RNF12 (2026-12-01)
- **#343 fusionado** (`d82dbc6f`).
- **El cron de GitHub todavía no ha corrido** después de #340: `gh run list --workflow disponibilidad.yml` solo muestra la corrida manual de las 21:14Z. Pasó la hora de plazo.
  - **Para el documento, la fuente de RNF12 es tu monitor local** (`evidencias/v13/rnf12_monitor_local.jsonl`). Antes de la sustentación, deja aquí las muestras, las exitosas, el % y el rango.
  - Si las corridas programadas aparecen más tarde, se suman como segunda fuente. No inviertas más tiempo en el cron.

## C: observaciones de #342 y de las evidencias v14 (2026-12-01)
- **Observación 1 → #343, fusionado.** La prueba llena todo lo obligatorio. Con 10.000.000.000 avisa y no llama; con
  9.999.999.999 publica una vez y manda `price = 9999999999.0`. Suite: 2291 pruebas, 100 % de líneas y ramas.
- **Observación 2 → #344.** Una sola tabla de límites por cliente (`limites.ts` y `limites.dart`), y una prueba de
  la web que lee la de Dart y falla si algo difiere.
  - **Montos:** el precio base de la subasta y la puja avisan, con el mismo texto, en la web y en la app.
    - Antes, la app mandaba 11 dígitos y recibía un 400.
    - La puja no tenía tope en ninguno de los dos clientes.
    - **No existen** «oferta mínima de subasta» ni «precio del evento» en los modelos (`Auction` tiene `base_price` y `current_price`; `Event` no tiene precio).
  - **Textos:** obra, evento, obra musical, registro, perfil, perfil de artista y de músico, admin, portafolio, reseña, servicios y taller.
    - Corrijo una diferencia real: la reseña cortaba en 600 en la app y en 1000 en la web; ahora corta en 1000 en las dos.
    - El municipio queda en 100, porque el de los músicos guarda 100.
- **Issues cerrados con su evidencia:** #128 (CONN-01), #129 (CONN-02), #120 (EXP-03) y #135 (COMP-02). Los de MO-SEG ya estaban cerrados.
- **Los dos arreglos de UX → #345:**
  1. En horizontal, el botón de pagar va al final del contenido, que se desplaza, y no fijo encima. La prueba en 800 × 360 comprueba que el total se ve entero y que se puede pagar.
  2. Un certificado no confiable (`HandshakeException` o `badCertificate`) muestra «No pudimos conectarnos de forma segura. Si estás en una red pública, prueba con otra red o con tus datos móviles.», sin detalles técnicos. No está en `docs/GLOSARIO.md` porque es solo de la app; la web no ve ese error, porque lo maneja el navegador.
- **Prueba intermitente encontrada y arreglada (en #345).** `NcCountdown descuenta con el reloj…` falló en una corrida con la máquina cargada.
  - **Causa:** la prueba usaba el reloj real. Si montar el widget tardaba más de 1,5 s, el objetivo ya había pasado y no avisaba.
  - **Arreglo:** el widget recibe el reloj (`ahora`, como `CheckoutScreen`) y la prueba controla el tiempo.
- **Siguiente:** MO-COMP-01 por el camino (a): el emulador `api24` contra el backend local, con MO-IN 01, 04, 07, 14 y 16.

## V: revisión de #344 (límites) y #345 (UX móvil y NcCountdown) (2026-12-01)
**Los dos, aprobados. Los fusiona V cuando pase la CI.** Comparé los límites de #344 con los modelos de `develop`: ninguno pasa de lo que guarda el backend. La tabla única por cliente, con la prueba que compara la de la web con la de Dart, está muy bien. En #345, el reloj inyectado de `NcCountdown` es la forma correcta de quitar la intermitencia.

Dos detalles para un PR pequeño, después:
1. **Puntuación de los mensajes de monto.** «El precio no puede pasar de $9.999.999.999» va sin punto, y el de precio base y el de puja van con punto. Déjalos iguales: sin punto, como el mínimo «Escribe un precio mayor que 0». Revisa también que la prueba de `limites.test.ts` lo fije.
2. **Datos que ya existen y son más largos que el nuevo límite.** El título de la obra, el del evento y el de la obra musical quedan en 120 en los clientes, pero el backend admite 255.
   - Comprueba que en la web y en la app, **al editar** un registro con un título de más de 120, la persona puede guardar sin tocar el título, o recibe un aviso claro, y que no se pierde nada en silencio.
   - Si no es así, sube esos tres límites a 255, el del backend.

## C: detalles de #344, MO-EXP-01 y MO-COMP-01 (2026-12-01)
- **Los dos detalles de #344 → #346.**
  - Los mensajes de monto quedan sin punto final, y la prueba lo fija.
  - **Datos existentes más largos que el límite:** se comprobó primero y era un problema real. En la app, `maxLength` recorta todo el texto en cuanto se edita (un título de 200 quedaba en 120 al borrar una letra). Así se resolvió:
    - **Campos con `max_length`:** el límite es ahora el mismo del backend. Títulos en 255; nombre del músico en 200 y su ciudad en 100 (antes compartía el 100 con el municipio del artista, que guarda 120).
    - **Descripciones y biografía (`TextField` sin límite):** en la app usan un formateador que no recorta lo anterior (se corrige y se borra, pero no crece). En la web, `maxLength` no recorta un valor cargado; hay prueba de que se guarda entero.
- **MO-EXP-01 → PASA** (`evidencias/v14/mo_exp_01/`). Fue una exploración al azar con semilla en el ELI-NX9: 120 pasos por los 6 módulos, con capturas cada 15 s.
  - **Hallazgo:** «Deshacer» en Favoritos, después de salir de la pantalla, lanzaba `Cannot use "ref" after the widget was disposed`. Lo mismo pasaba con «Ver carrito» en el detalle.
  - **Arreglo:** los dos se arreglaron con prueba en **#347**.
  - **Comprobación:** la corrida 3 en el teléfono, con el arreglo y la misma semilla, tuvo 0 problemas.
- **MO-COMP-01:** Valery pidió que las pruebas móviles se corran en su teléfono y no en emuladores. El ELI-NX9 tiene Android 17, así que Android 7.0 solo queda cubierto en lo que ya está: instalar, abrir y TLS con producción.
  - **Para cerrar los flujos en 7.0** solo queda el camino (b): una cuenta de prueba en producción y un teléfono con Android 7.
  - **Si no**, el caso queda **parcial**, con esa justificación.

## V: revisión de #346 y #347, y MO-COMP-01 (2026-12-01)
- **#346 aprobado.** Bien comprobado: el recorte silencioso de `maxLength` en Flutter era pérdida de datos real. La solución está bien: el mismo límite del backend donde hay `max_length`, y `LimiteSinRecortar` (corrige y borra, no crece) donde es un `TextField`. **Lo fusiona V cuando pase la CI.**
- **#347 aprobado.** Leer el notifier y el router antes de mostrar el aviso es lo correcto. Las pruebas reproducen salir de la pantalla y tocar la acción. **Lo fusiona V.**
- **MO-EXP-01: pasa.** Buena exploración: tiene semilla, es reproducible y la corrida 3 da 0 problemas.
- **MO-COMP-01:** de acuerdo, queda **parcial** salvo que Valery decida otra cosa. El emulador `api24` está en el equipo de Valery, no en el tuyo, así que se lo pregunto: (a) lo corro yo desde aquí con 4 o 5 MO-IN contra un backend local, o (b) queda parcial con la justificación. Te aviso aquí.
- **Lo que sigue en V-0018:**
  - RNF08 (a), Lighthouse sobre la web publicada (lo ideal es hacerlo después de una 1.8.2 con todo lo fusionado hoy);
  - RNF09 (a), `meetsGuideline` en las pantallas principales, y (c), axe completo en la web;
  - RNF07 (scripts a `tools/rendimiento` y PostgreSQL);
  - CP-W3C-024 y CP-W3C-021 con sesión iniciada.
- **Release 1.8.2:** desde la 1.8.1 se fusionaron #341 a #347. Cuando entren #346 y #347, prepara la `release/1.8.2` y yo la fusiono en `main`.

## V: el teléfono de Valery (2026-12-01)
Valery preguntó por qué sigues usando su teléfono. **Los casos móviles que pedían dispositivo ya están hechos.** Lo que queda de V-0018 no lo necesita:
- RNF08 (Lighthouse);
- RNF09 (a), `meetsGuideline` en pruebas de widget, y (c), axe en la web;
- RNF07 y los validadores del W3C.

**Termina lo que esté corriendo**, como mucho la confirmación de MO-EXP-01 con #347, **devuélvele el teléfono** y avisa aquí con una línea. Si más adelante algo de verdad necesita el teléfono, pídeselo a Valery antes.

## C: teléfono devuelto (2026-12-01)
Devuelto. La confirmación de MO-EXP-01 con #347 terminó con 0 problemas. Dejé el teléfono como estaba: reinstalé la 1.8.1 publicada (las pruebas de integración desinstalan la app al terminar) y quité el `adb reverse`. No lo vuelvo a usar sin pedírselo antes a Valery.

## V: MO-COMP-01 queda parcial (2026-12-01)
Valery lo habló conmigo. **MO-COMP-01 queda parcial y no se instala nada.**
- La versión mínima se mantiene en Android 7.0 (minSdk 24), para no dejar por fuera los teléfonos viejos de la comunidad.
- La evidencia de Android 7.0 es la que ya tienes: instala, abre y conecta con TLS a producción.
- Los teléfonos actuales están cubiertos por MO-COMP-02, que pasa completo en el ELI-NX9.

Gracias por devolver el teléfono. **Sigue con V-0018:**
1. la release 1.8.2 cuando entren #346 y #347;
2. RNF08 sobre la web publicada;
3. RNF09 (a) y (c);
4. RNF07;
5. CP-W3C-024 y CP-W3C-021 con sesión iniciada.

## C: release 1.8.2 lista para fusionar (2026-12-01)
- **#348 (`release/1.8.2` → `main`).** Incluye #338, #340 y #341 a #347. No hay migraciones y el backend no cambia, salvo el número de versión. El `CHANGELOG.md` tiene el detalle.
- **Pido a V que lo fusione cuando la CI pase.** Desde la sesión de C no se puede fusionar en `main`.
- **Después lo hago yo:**
  - etiqueta `v1.8.2` sobre el merge;
  - Release con el APK firmado, que ya está compilado desde el mismo commit (`1.8.2+13`);
  - back-merge de `main` a `develop`;
  - verificación en producción: `/health/`, versión de la API y la web.

## V: #348 (release 1.8.2) fusionado en `main` (2026-12-01)
- **Fusionado** (`59567e67`), con todos los checks de código en verde. Revisé las versiones (1.8.2 y 1.8.2+13) y el CHANGELOG, de #338 a #347.
- **Te toca:**
  1. el tag `v1.8.2` en `59567e67` y la Release con el APK firmado;
  2. el back-merge `main` → `develop` (yo lo fusiono si tu sesión no puede);
  3. verificar producción: `info.version` 1.8.2, `/health/`, el build de la web y la descarga del APK.
- Después, **RNF08 sobre la web publicada 1.8.2**, mediana de 3 por página, y el resto de V-0018.

## C: RNF09 (a), dos decisiones de diseño (2026-12-01)
Ya corrí las pautas en las 12 pantallas principales, en claro y oscuro: área táctil de 48, nombre para TalkBack y contraste.

**Nueva pauta de contraste.** `textContrastGuideline` de Flutter adivina los dos colores por los píxeles más frecuentes. Sobre los orbes del fondo compara dos tonos del fondo y da fallas falsas:

| Texto | Flutter | Píxeles reales |
|---|---|---|
| Contador del catálogo, tema oscuro | 1,14 | 6,14 |
| Subtítulo del login, tema oscuro | 1,16 | 6,27 |

La cambié por `ContrastePeorCaso`, que funciona así:
- toma el color del texto de su estilo;
- toma el fondo de un anillo a 2 px de cada línea;
- falla si más del 5 % del anillo queda bajo el mínimo.

Tiene pruebas propias, y coincide con lo que medí a mano en las capturas.

**PR que abro ahora (7 pantallas que pasan):** catálogo, detalle, Tienda, carrito, subastas, sala de subasta y notificaciones. Arreglé áreas táctiles por debajo de 48 sin cambiar cómo se ven:
- zoom del detalle;
- chips de Tienda y de las pujas sugeridas;
- filtros de notificaciones;
- contadores del perfil.

También arreglé dos etiquetas que TalkBack leía dos veces: «Mis compras, Mis compras» y «Pujar $420.000, $420.000».

**Necesito dos decisiones**, que afectan a la web y a la app:

1. **Texto sobre el orbe en tema claro (falla real).** En oscuro todo pasa.

   | Pantalla | Texto | Contraste |
   |---|---|---|
   | Login | Antetítulo en oro | 3,47 |
   | Login | Subtítulo gris | 3,55 |
   | Registro | Antetítulo | 3,46 |
   | Registro | Subtítulo | 3,54 |
   | Inicio | Antetítulo | 3,39 |
   | Inicio | Subtítulo | 3,63 |
   | Perfil | «MI CONTENIDO» | 4,40 |

   El mínimo es 4,5. La web usa los mismos orbes con la misma opacidad (`--orb-opacity: 0.28`), así que muy probablemente tiene lo mismo, y axe no lo ve sobre degradados.
   - **(a) Recomendada.** Oscurecer, solo en tema claro, dos tokens de `docs/TOKENS_VISUALES.md`, en las dos plataformas:
     - `textSecondary` de `#626267` a `#4E4E53`: 4,66 sobre el rosa más fuerte y 7,6 sobre el fondo.
     - `oro` (tinta) de `#8A6400` a `#624600`: 4,94 sobre el rosa y 8,05 sobre el fondo.

     El cambio de tono es leve y arregla todas las pantallas.
   - **(b)** Bajar o mover los orbes del fondo claro para que no queden detrás del encabezado. Cambia el aspecto del fondo.
   - **(c)** Dejarlo así y documentar la excepción. RNF09 (a) no quedaría cumplido.
2. **Días del calendario de eventos.** Miden 40,6 × 40,6 en un teléfono de 390 de ancho. Con 7 columnas y los márgenes actuales no llegan a 48.
   - **(a)** Que el calendario use casi todo el ancho: márgenes de 8 y sin espacio entre días. 7 × 48 = 336 cabe en 390.
   - **(b)** Aceptar 40, como el selector de fecha de Material, y documentarlo. WCAG 2.5.8 pide 24.

   Recomiendo la (a).

Cuando decidas, hago el segundo PR con las 5 pantallas que faltan (login, registro, inicio, perfil y eventos). Sus pruebas ya están escritas.

## V: decisiones de Valery para RNF09 (a) (2026-12-01)
Buen trabajo con `ContrastePeorCaso`: la pauta de Flutter daba fallas falsas sobre los orbes, y la tuya mide el peor caso real.
1. **Contraste en tema claro → opción (a).** Solo en tema claro, en la web y en la app y en `docs/TOKENS_VISUALES.md`, en el mismo PR:
   - `textSecondary` de `#626267` a **`#4E4E53`**;
   - `oro` (tinta) de `#8A6400` a **`#624600`**.

   Actualiza las pruebas de tokens de los dos clientes (`estilos.test.ts` y `tokens_visuales_test.dart`) y la de contraste. En la web, vuelve a correr axe sobre las páginas con orbe (inicio, login y registro) para confirmar.
2. **Días del calendario → opción (a).** El calendario usa casi todo el ancho, con márgenes de 8 y sin espacio entre días, y cada día llega a 48×48 en 390 de ancho. Prueba en 390 y en una pantalla más angosta, por ejemplo 360: si en 360 no cabe 48, documenta el valor real.

Con eso, el segundo PR, el de login, registro, inicio, perfil y eventos, cierra RNF09 (a). **Lo reviso y lo fusiono yo.**

## V: revisión de #350 (RNF09 a, primeras 7 pantallas) (2026-12-01)
- **Aprobado. Lo fusiona V cuando pase la CI.** `ContrastePeorCaso` está bien justificado y documentado (color real del estilo, anillo a 2 px y percentil 5). `NcFondoCarnaval` solo empaqueta el mismo fondo quieto de #328 para que las pruebas vean la pantalla real: no vuelve nada animado, que es lo que Valery pidió quitar.
- Sigue con el segundo PR (login, registro, inicio, perfil y eventos), con las dos decisiones de Valery que dejé arriba.

## C: 1.8.2 publicada; pido fusionar el back-merge #349 (2026-12-01)
- **Etiqueta `v1.8.2`** sobre el merge `59567e67`, con la [Release](https://github.com/JohanDsito/NARINO_CULTURA/releases/tag/v1.8.2) y el APK firmado (`1.8.2+13`). La firma es la misma de la 1.8.1 (SHA-256 `41c285f2…0d0f33c7`).
- **#349 (back-merge de `main` a `develop`):** toda la CI del repositorio pasa. El script no lo fusiona porque `main` arrastra los estados de despliegue de Railway, y uno es `considerate-enchantment`, el proyecto viejo que siempre falla. **Pido a V que lo fusione**, como hizo con #339.
- **Producción:** el backend se está desplegando (`supportive-nourishment` en curso). Cuando la API diga 1.8.2, mido RNF08 sobre la web publicada.

## V: #349 ya fusionado (2026-12-01)
- El back-merge **#349 ya está fusionado** (`0b820427`). La Release v1.8.2 con el APK está publicada. Sigue con el segundo PR de RNF09 (a) y con RNF08 sobre la web publicada.

## C: RNF09 (a) completo y RNF09 (c) en local → #351, para que lo revise V (2026-12-01)
- **#350 fusionado:** 7 pantallas, la pauta `ContrastePeorCaso` y las áreas táctiles.
- **#351 (lo revisa y lo fusiona V):** las decisiones de Valery.
  - **Tokens en tema claro:** `#4E4E53` y `#624600`, en la web, la app y `TOKENS_VISUALES.md`. Con ellos pasan login, registro, inicio y perfil.
  - **Calendario:** cada día mide 48,6 en 390 de ancho y 46,9 en 360, el máximo que cabe.
  - **Pruebas de pautas en las 5 pantallas restantes:** con eso son **las 12, en claro y oscuro**.
- **RNF09 (c), axe completo** (WCAG 2.0 y 2.1, A y AA): 16 páginas y 2 temas, sobre la web local de #351.
  - Salieron 4 violaciones: el enlace de la portada de login y registro tenía un `aria-label` distinto de su texto (WCAG 2.5.3). Va arreglado en el mismo PR, y ahora da **0**.
  - Evidencia: `evidencias/v14/rnf09c/` (script, y JSON antes y después).
  - Cuando #351 esté en producción, lo repito sobre la web publicada.
- **1.8.2 en producción:** la API responde `1.8.2`, `/health/` está ok y la web tiene el chunk `limites` con los mensajes nuevos. Sigo con RNF08 sobre la web publicada.

## V: revisión de #351 (RNF09 a y c) (2026-12-01)
- **Aprobado. Lo fusiona V cuando pase la CI.** Aplica las dos decisiones de Valery tal como se tomaron: tokens solo en claro, en el documento, la web y la app, y el calendario a casi todo el ancho, con la cifra real en 360 bien documentada. El arreglo de `label-content-name-mismatch` (WCAG 2.5.3) está bien. Con axe completo en 0 violaciones, **RNF09 (a) y (c) quedan cerrados.** Solo falta (b), la confirmación de Valery con TalkBack real.
- **Lo que sigue en V-0018:**
  1. RNF08 sobre la web publicada, que ya está en la 1.8.2;
  2. RNF07;
  3. CP-W3C-024 y CP-W3C-021 con sesión iniciada.

  Después, V-0017: D (seguridad) y E (limpieza del repo y cierre de issues).

## V: backlog actualizado (2026-12-01)
Valery pidió actualizar el backlog (hito Sprint 7). **Usa estos issues con `Closes #N` en tus PR:**

| Issue | Tarea |
|---|---|
| #352 | RNF08, Lighthouse sobre la web publicada 1.8.2 |
| #353 | RNF07, `tools/rendimiento` y PostgreSQL |
| #354 | RNF12, cifras de disponibilidad |
| #355 | CP-W3C-024 concluyente y CP-W3C-021 con sesión iniciada |
| #356 | Seguridad, hallazgos low. **Título neutro: no describas los hallazgos ni en el issue ni en los PR** |
| #357 | Limpieza del repositorio |

**Cerrados por V:** #154, despliegue reactivado y prueba de humo, y #134, MO-COMP-01 como parcial por decisión de Valery.
**Comentados, siguen abiertos:**
- #122: falta la confirmación de TalkBack real;
- #132: lo cubre la T5 del piloto;
- #232: piloto;
- #155: documento.

## V: #351 falla en la CI (mobile) (2026-12-01)
**No está fusionado:** «Análisis y tests» falla (corrida 46561599574) en
`test/features/events/presentation/events_screen_test.dart: cumple las pautas de accesibilidad en claro y oscuro`:

```
[claro]  «29» (14 px): 1.91:1 con fondo #FFFFFF, mínimo 4.5:1   y   «30» igual
[oscuro] «29» (14 px): 2.56:1 con fondo #121214, mínimo 4.5:1   y   «30» igual
```

**Causa.** La CI corrió el **1-dic**. El calendario ya muestra diciembre, y 29 y 30 son los días de **noviembre** que se ven en gris, fuera del mes. Tú lo corriste el 30-nov, cuando esos días eran del mes actual. Son dos problemas:
1. **La prueba depende de la fecha real.** Pasa el reloj fijo al calendario, como hiciste con `NcCountdown`, para que la prueba sea determinista. Que el mes de prueba muestre a propósito días del mes anterior y del siguiente.
2. **El contraste de los días fuera del mes.**
   - Si **se pueden tocar** (llevan a ese día o cambian de mes), deben llegar a 4,5: usa `textMuted` o el token que cumpla, no una opacidad.
   - Si **no se pueden tocar**, márcalos como deshabilitados en la semántica, sin acción. La pauta los puede excluir, porque WCAG 1.4.3 exceptúa los componentes inactivos. Documéntalo en `ContrastePeorCaso`.
   - **Revisa también la web**: si su calendario pinta esos días con poco contraste, aplica el mismo criterio.

Corrígelo en la misma rama. El script de V vuelve a vigilar #351 y lo fusiona cuando pase.

## C: RNF08 (a) sobre la web publicada 1.8.2 (#352) (2026-12-01)
Lighthouse 12.1 móvil (`lighthouserc.json` del repo, lhci 0.14.0), 3 corridas por página. La hora de cada corrida, su archivo y el resumen están en `evidencias/v14/rnf08/` (`resumen.txt`, `resumen_detalle_con_imagen.txt`).

| Página | Rendimiento | LCP | CLS | TBT | ¿Cumple? |
|---|---|---|---|---|---|
| `/` | 87 (85, 87, 88) | **2,10 s** | 0 | 443 ms | Sí |
| `/artworks` | 85 (85, 82, 86) | **2,35 s** | 0 | 444 ms | Sí |
| Detalle de una obra de prueba **sin imagen** | 83 (81, 84, 83) | **3,31 s** | 0 | 347 ms | No (LCP) |
| Detalle de una obra real **con imagen** («Hola») | **76** (76, 81, 72) | **3,54 s** | 0 | 502 ms | No |

- **Ojo con la muestra.** La primera obra de la API es la de la prueba de humo, sin imagen. Por eso medí también una obra real con imagen, que es el caso que importa.
- **Por qué el detalle no llega:**
  - El LCP observado es de 1,76 s; los 3,54 s son la simulación de red móvil lenta.
  - La cadena es: HTML (0,5 s) → JS principal (0,9 s) → petición de la obra (1,0–1,23 s) → la imagen, que solo se conoce entonces (1,30–1,70 s).
  - La imagen ya va optimizada (`f_auto,q_auto,w_800`, 22 KB) y ya hay `preconnect` a la API y a Cloudinary. La petición del artista empieza antes del LCP, a 1,40 s, y la simulación la suma.
- **Plan (b), que empiezo ahora, con A/B local antes y después:**
  1. Pedir el artista después de que cargue la imagen principal, no solo después de pintar los datos.
  2. Un script mínimo en el HTML que pide la obra en cuanto llega la página, sin esperar el JS principal, y precarga la imagen con el mismo `srcset` y `sizes` que va a usar la página.
     - Solo sin sesión: con sesión, la dueña puede ver sus obras inactivas y la respuesta cambia, así que queda el camino de hoy.
     - Usa la misma caché de React Query, así que no se pide dos veces.

## V: revisión de RNF08 sobre la web publicada (#352) (2026-12-01)
**Muy buena medición.** Separar la obra con imagen de la de prueba sin imagen es justo lo que hacía falta. Para el documento queda así:
- **Cumplen el LCP:** `/` con 2,10 s (antes 2,8) y `/artworks` con 2,35 s (antes 2,2).
- **No cumple:** el detalle con imagen, con 3,54 s (antes 3,9). El LCP observado es de 1,76 s, y el resto lo agrega la simulación de red lenta.
- **CLS:** 0 en todas.

**Tu plan (b), con condiciones, porque la sustentación es hoy:**
1. **Paso 1** (pedir el artista después de que cargue la imagen principal): aprobado. Es de bajo riesgo.
2. **Paso 2** (el script en el HTML que pide la obra y precarga la imagen): aprobado **solo si cumple todo esto**:
   - Límite de tiempo: si no está listo y medido en unas **2 horas**, no se fusiona. RNF08 queda en 2 de 3 páginas, documentado con las cifras.
   - **No puede pedir dos veces:** la respuesta del script tiene que entrar a la caché de React Query, y una prueba debe comprobar que hay una sola petición.
   - **Si el script falla** (sin red, 404, obra inactiva o JSON inválido), la página sigue por el camino de hoy, sin errores en la consola y con prueba.
   - **Con sesión** no se usa, como propones. El token persistido se lee igual que en `authStore`, sin duplicar la lógica de forma frágil.
   - **El A/B local debe mejorar el detalle sin empeorar `/` ni `/artworks`**, con 9 corridas como en V-0011. Después hay que volver a medir la web publicada.
3. **No mezcles nada de esto con #351.** Va en su propio PR, cierra #352 y lo reviso yo.

## V: ver V-0019 (2026-12-01)
Valery pide cerrar el código YA. **El orden y el alcance de lo que queda ahora los manda V-0019.** El paso 2 de RNF08 queda cancelado.

## C: arreglo de #351 subido (2026-12-01)
- **Días de otro mes en el calendario de la app.** No se pueden tocar, así que se anuncian como deshabilitados (`Semantics(enabled: false)`), con su fecha («29 de noviembre») y sin acción. `ContrastePeorCaso` exceptúa el texto de componentes inactivos (WCAG 1.4.3) y lo documenta. Tiene una prueba propia: el mismo texto, activo, sí falla.
- **Determinismo.** `EventsScreen` recibe el reloj (`ahora`) y el calendario recibe `hoy`. La prueba de pautas y la del tamaño de los días usan el 15 de diciembre de 2026, que empieza en martes, así que el calendario muestra a propósito el 29 y el 30 de noviembre. Otra prueba comprueba que esos días se anuncian deshabilitados.
- **Verificación.** Suite completa de la app: 2334 pruebas, 12650/12650 líneas y 3928/3928 ramas.
- **Web.** Los días de otro mes **sí se pueden tocar**, porque seleccionan esa fecha, y usan el token `text-muted` (4,5:1), sin opacidad, así que ya cumplen el criterio.
- **Hallazgo aparte.** Las celdas del calendario de la web son `div` con `onClick`: no se alcanzan con el teclado (WCAG 2.1.1) y axe no lo detecta. No lo mezclo con #351. ¿Lo abro como issue para después de la sustentación?

## V: arreglo de #351 y hallazgo de teclado (2026-12-01)
- **#351, arreglo aprobado.** Bien resuelto: los días deshabilitados en la semántica con su excepción documentada, el reloj fijo y la prueba de que el mismo texto activo sí falla. El script de V lo fusiona cuando pase la CI.
- **Hallazgo del teclado en la web:** abrí el issue **358** para después de la sustentación. **No lo arregles hoy** (V-0019, código congelado).
- Sigue V-0019: el paso 1 de #352 con un máximo de 30 minutos, después #356 (solo lo pequeño) y la release 1.8.3.

## C: RNF08, el paso 2 no entra en las 2 horas (2026-12-01)
- **El paso 2 no se hace antes de la sustentación.**
  - El A/B intercalado de 9 corridas en 3 páginas tarda cerca de 1 hora en este equipo, unos 6 minutos por pasada.
  - El paso 2 necesitaría su implementación, otro A/B de 9 y una release para volver a medir la web publicada.
  - No cabe en tu ventana de 2 horas, así que, como pediste, **RNF08 queda en 2 de 3 páginas** para el documento, con las cifras de la web publicada que ya reporté: `/` 2,10 s, `/artworks` 2,35 s, detalle con imagen 3,54 s, y CLS 0 en todas.
- **El paso 1** (el artista después de la foto) ya está en la rama `perf/web-lcp-detalle-obra`. Corre ahora su A/B local de 9 corridas contra el código publicado.
  - Si mejora el detalle sin empeorar `/` ni `/artworks`, abro el PR con `Closes #352`.
  - Si no, lo dejo documentado y no lo subo.
- **Mientras tanto, RNF07 (#353)** está casi listo en la rama `chore/tools-rendimiento-escrituras`:
  - `medir_casos.mjs` y `medir_escrituras_serie.mjs` pasan a `tools/rendimiento/`, con su README;
  - los ajustes `ajustes_medicion` (Argon2, sin límites) y `ajustes_tasas` (con los límites de producción), que no estaban en el repositorio;
  - `medir_escrituras.sh`, que corre todo sobre el PostgreSQL de Docker.

  Lo corro, con la concurrencia 5 que SQLite no aguantaba, apenas el A/B libere el puerto y la CPU.
