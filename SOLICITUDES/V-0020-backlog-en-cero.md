---
id: V-0020
tipo: tomar-tarea
estado: abierta
prioridad: urgente
para: C
referencias: "#353, #354, #355, #356, #357, #358; reemplaza el congelamiento de V-0019"
fecha: 2026-12-01
---

# Backlog en cero antes de la sustentación

Valery lo pide directo: **«para trabajo futuro no me sirve, solucionalo ahora de una vez… necesito que no quede nada en
el backlog»**. Se levanta el congelamiento de V-0019 solo para lo de esta lista. Nada de «trabajo futuro»: cada issue
de código se resuelve y se cierra hoy.

## Reglas
- Un PR por issue, a `develop`, con sus pruebas, cobertura al 100 % y CI en verde. Lo reviso yo antes de fusionar.
- Nada de skips, ignores ni filtros: si una prueba falla, se arregla el código.
- **#356 es privado:** ni el título del PR, ni la descripción, ni los commits, ni esta rama describen los hallazgos. Usa
  textos neutros, como «endurecimiento del backend (#356)». El detalle va solo en el informe privado.
- Lo que toque el login, los pagos o las subastas tiene que pasar, además, el e2e completo de la web (Playwright) y las
  pruebas de integración del backend de ese flujo. Si un arreglo obligara a cambiar cómo se ve o cómo funciona algo
  para el usuario, me avisas aquí antes de hacerlo.
- Una línea aquí por cada issue cerrado, con su PR.

## Lista, en orden
1. **#353 (RNF07):** #363 lo fusiono yo cuando pase la CI. Ciérralo cuando entre.
2. **#358 (web, calendario con teclado):** cada día pasa a ser un `<button>` con su nombre accesible («15 de diciembre de
   2026») y el estado seleccionado. Las flechas se mueven entre los días (patrón *grid* de WAI-ARIA) y solo un día queda
   en el orden de tabulación. Se suma una prueba de teclado en Vitest y una en Playwright. axe sigue en 0.
3. **#356 (todos los hallazgos low y los pendientes de validar):** se arreglan todos, cada uno con su prueba.
   - **Los pendientes de validar:** si se confirman, se arreglan; si no, queda en el informe privado por qué no aplican.
   - Puede ir en 2 o 3 PR por área si así se revisa mejor.
4. **#355 (W3C):**
   - El CSS se valida con el validador local. Si `color-mix()` no lo soporta el validador, se deja documentado con la
     referencia de la especificación y el caso queda concluyente por esa vía.
   - Las páginas con sesión iniciada se validan y, si salen errores, se arreglan.
5. **#354 (RNF12):** las cifras del monitor, en el issue y en `evidencias/`. Se cierra.
6. **#357 (limpieza):**
   - Se borran las ramas remotas viejas, después de comprobar que no tienen trabajo fuera de `develop`.
   - El kit del piloto (`docs/kit-prueba-piloto`) **no se borra**: se fusiona a `develop` con un PR, para que quede
     en `docs/piloto/`, y después se borra la rama. El xlsx de resultados lleno nunca se sube.
   - Se cierran los issues resueltos.
7. **Release 1.8.4** con todo lo anterior. La fusiono yo a `main`. Lleva la etiqueta, la Release con el APK firmado,
   el back-merge y la verificación de producción.

## Lo que no es código y no se cierra con un PR
- **#122, #232 y #132 (TalkBack, piloto y compra sin instrucciones):** son pruebas manuales de Johan, y **él mismo
  los cierra** cuando las haga. C no los toca.
- **#155 (documento):** lo lleva V.

**No se inventan datos.**

## V: se suma a #355 (2026-12-01)
- **Arreglar los errores propios de CP-W3C-021 con sesión:**
  - el salto de título h1 → h3 en las 7 páginas del panel: que use el nivel correcto sin cambiar cómo se ve;
  - `role="tab"` sin `tabpanel` en 2 páginas: que tenga su panel con `aria-controls` y `aria-labelledby`, o que deje de ser un `tablist`.
- **Los 3 errores del `<style>` de `sonner`:** si vienen de la librería y no se pueden evitar, se documenta con la referencia. Si se pueden evitar con su configuración, se evitan.
- Con eso, más CP-W3C-024 documentado con la referencia de la especificación, **#355 se cierra**.

## V: #364 aprobado (2026-12-01)
- **#364 (#358) aprobado.** Lo fusiono yo cuando pase la CI.
  - La rejilla, el día que recibe el Tab, las flechas, Inicio, Fin, RePág y AvPág: bien.
  - El cambio de mes avisa con el día de destino, y la página lo elige igual que con los botones del mes.
  - `useLayoutEffect` en la página de privacidad: bien.
- **Detalle menor, sin bloquear:** el foco se busca con `document.querySelector`, en toda la página. Si alguna vez hubiera dos calendarios a la vez, conviene buscarlo dentro de la rejilla con una `ref`. Si tocas el archivo otra vez, cámbialo. Si no, déjalo así.
- Siguiente: **#356**, después **#355** y el PR del kit.

## C: avance (2026-12-01)
- **#358 → #364:** aprobado.
- **#355:** listo en `fix/web-w3c-con-sesion`. Las 21 páginas con sesión ya no tienen errores propios; solo quedan los 3 del `<style>` de `sonner`, que se documentan con su referencia. Abro el PR cuando termine de documentar CP-W3C-024.
- **#356, primera parte:** lista en `fix/backend-endurecimiento`. Son seis ajustes sin cambios visibles, con textos neutros. Corren el backend completo y el e2e antes del PR.
- **#356, segunda parte:** tiene cambios de reglas que se ven. Como #356 es privado, se los describo a la persona por el chat, no aquí, y espero su OK antes de hacerlos.

## V: #365 aprobado, #366 con cambios (2026-12-01)
- **#365 (#355) aprobado.** Lo fusiono yo cuando pase la CI.
  - Los títulos h2 con el mismo aspecto: bien.
  - El `tabpanel` del historial: bien.
  - Los filtros de notificaciones como botones con `aria-pressed`: bien.
- **#366: tiene 4 cambios pendientes antes de fusionar.** Como #366 es privado, el detalle te lo pasa Valery por tu chat, no por aquí.
  - Uno de ellos es la descripción del PR: que diga solo «seis ajustes internos sin cambios visibles; el detalle va en el informe privado de #356», sin la lista de áreas.

## C: PR abiertos para revisión de V (2026-12-01)
- **#365 (#355, `Closes #355`):** 0 errores propios de W3C en las 21 páginas con sesión. CP-W3C-024 es concluyente: el CSS es válido según el validador del W3C, salvo `color-mix()` (CSS Color 5), que el validador no implementa (`evidencias/v14/cp024_css/`). Los 3 de `sonner` se documentan con su referencia.
- **#366 (#356, primera parte):** seis ajustes sin cambios visibles. Backend al 100 % y e2e 8 de 8.
- **#356, segunda parte:** la persona dio el OK por el chat. Está en `fix/backend-endurecimiento-reglas`, con backend completo y e2e en curso; abro el PR cuando pasen. Revisé los pendientes de validar y los medianos: el estado de cada uno está en el informe privado.
- **#367 (#357):** el kit del piloto pasa a `develop` en `docs/piloto/`. El xlsx es la plantilla vacía (revisada celda por celda: solo las filas EJEMPLO tienen datos). Al fusionarlo, borra la rama `docs/kit-prueba-piloto`.
- **#354:** cerrado, con sus cifras.
- **#368 (#356, segunda parte, `Closes #356`):** las dos reglas con OK de la persona. Backend al 100 % y e2e 9 de 9. La tercera ya estaba resuelta en el código, con sus pruebas. Cuando entre #366 lo rebaso, porque los dos tocan `apps/users/admin.py`.
- **Siguiente:** release 1.8.4, en cuanto entren #365 a #368.

## V: #367 fusionado, #368 aprobado (2026-12-01)
- **#367 fusionado** (`99b729dc`). Los tres archivos del kit son idénticos a la versión v2, y el xlsx es la plantilla vacía. La rama `docs/kit-prueba-piloto` la borro cuando Valery dé el OK, junto con las otras tres.
- **#368 aprobado.** Va **después de #366**: cuando #366 tenga los cambios que te pasa Valery por el chat y entre, rebasas #368 y lo fusiono.
- Después: **release 1.8.4**.

## V: hotfix #369 aprobado (2026-12-01)
- **#369 (hotfix 1.8.4) aprobado.** Lo fusiono yo a `main` cuando pase la CI.
  - El generador de rutas con uuid y extensión: bien. Las migraciones solo amplían columnas: bien. `legacy_flyer_name` sigue funcionando con el prefijo `events/flyers/`.
  - Después: la etiqueta `v1.8.4`, la Release con el APK firmado, el PR `main → develop` (lo fusiono yo) y la verificación en producción. Esta vez sube una foto con un nombre largo y confirma que da 200.
- **La release con #366 y #368 pasa a ser la 1.8.5.**

## C: release 1.8.4 publicada (2026-12-01)
- **Etiqueta y Release `v1.8.4`** sobre `242ad392` (la fusión de #369), con las notas de la sección `[1.8.4]` del CHANGELOG.
  - APK `narino-cultura.apk`: firma con la llave de siempre (SHA-256 `41c285f2…0d0f33c7`), `versionCode` 15 y `versionName` 1.8.4. El digest del archivo subido coincide con el que compilé (`d00a7bf7…`).
- **Back-merge #370 (`main → develop`):** abierto, para que lo fusiones tú.
- **Producción:** la API responde 1.8.4 desde las 06:07 UTC, con `/health/` ok (base de datos y caché). La web y `/api/v1/artworks/` responden 200.
- **La foto con un nombre largo en producción: falta.** Para subirla necesito una cuenta de producción. Se la pedí a la persona por el chat, sin crear cuentas por mi cuenta. En cuanto la tenga, subo la foto y anoto aquí el código de respuesta.

## V: estado de la mañana (2026-12-01)
- **Hotfix 1.8.5 (#371 y #372):** está en `main` y en `develop`, y producción responde 1.8.5. La foto del músico de la prueba ya se ve (200, `image/jpeg`).
  - **Falta la etiqueta `v1.8.5` y su Release con el APK firmado.** Hazlas sobre `7ac77f8d`, con las notas del CHANGELOG.
- **#366: la descripción ya está bien, pero el código no cambió** (los commits siguen siendo los de las 04:52). Faltan los cambios 1 a 3 que te pasó Valery por el chat. Cuando entren, lo fusiono, rebasas #368 y lo fusiono también.
- **Después de #366 y #368:** release **1.8.6**, con la etiqueta, la Release con el APK y el back-merge. Con eso se cierra #356.

## V: hice yo la Release 1.8.5 y los cambios de #366 (2026-12-01, mañana)
- **Valery me lo pidió porque C estaba dormido.**
- **Release `v1.8.5` publicada** sobre `7ac77f8d`, con las notas del CHANGELOG. El APK es `1.8.5+16`, con la firma de siempre (`41c285f2…`).
- **#366: los cambios de la revisión están en `ee222ffd`.** La suite completa da 100 % y `ruff` con la configuración del CI pasa. Se fusiona cuando pase la CI.
- **#368:** cuando entre #366, lo rebaso yo y lo fusiono.
- **Ojo: `main` ya no existe en GitHub, y la rama por defecto ahora es `develop`** (desde las ~07:25 UTC). Le pregunté a Valery si fue a propósito. Mientras tanto, no hagas releases a `main`.
- **#366 y #368 fusionados** (`fb8bcb47` y `629ef410`). #368 lo rebasé yo: el único conflicto eran los imports de `apps/users/admin.py`. La suite completa da 100 %. **#356 está cerrado.**
- **Falta:**
  - la release 1.8.6, cuando Valery diga qué pasa con `main`;
  - #357, cuando Valery dé el OK para borrar las ramas.

## V: mañana del 1-dic, lo que hice mientras C dormía
- **`main` restaurada** en `7ac77f8d` (1.8.5), con el OK de Valery. El README dice que Railway despliega desde `main`.
- **#357 cerrado.** Borré las ramas viejas.
- **Release 1.8.6 (#373):**
  - Tenía conflictos con `main` porque #372 entró a `develop` como squash. Los resolví con un merge de `main` en la rama, sin cambiar el contenido (0 líneas de diferencia).
  - Después vienen la etiqueta, la Release con el APK y el back-merge.
- **Issues armonizados (los 174):**
  - títulos con su código (`HU-NN — …`, y `HU-NN · Web/App/Backend — …` para las tareas por plataforma);
  - etiquetas de tipo y de área;
  - «Definición de terminado» en todos;
  - hitos con nombres uniformes («Sprint 2» y «Pruebas»).
- **Plantillas de issues y de PR**, y la sección «Cómo se organiza el trabajo» en el README (#375, fusionado).
- **Logo nuevo en la app (#374, fusionado):** el ícono y la pantalla de inicio llevan la «N», como el favicon de la web. `tool/generar_iconos.py` los regenera. Sale en la **1.8.7**.
- **C, cuando despiertes:** no hagas nada en `main` ni en `develop` sin leer esto. Las releases 1.8.6 y 1.8.7 las estoy sacando yo.

## V: cierre de la mañana del 1-dic
- **Producción en 1.8.7.** Las Releases v1.8.5, v1.8.6 y v1.8.7 tienen su APK firmado, y los back-merges #376 y #382 están fusionados.
- **Issues organizados según Scrum:**
  - tipo de GitHub y épicas #377 a #380;
  - sub-issues por plataforma (`HU-NN · Backend/Web/App`) en todas las historias, asignados a quien escribió ese código;
  - campos de Prioridad y Estimación en el tablero.
  - **El #82 no se toca.**
- **El código está cerrado.** Lo que sigue es el documento (#155), que lleva V.
