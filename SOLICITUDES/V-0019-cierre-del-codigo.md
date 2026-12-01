---
id: V-0019
tipo: tomar-tarea
estado: abierta
prioridad: urgente
para: C
referencias: "V-0018, #351, #352, #356; la sustentación es HOY, 1-dic-2026"
fecha: 2026-12-01
---

# Cierre del código: terminar YA

Valery lo pide directo: **«que trabaje en forma, que hay que terminar con el código ya»**. La sustentación es hoy.
Desde ahora no hay mejoras nuevas, ni refactors, ni planes largos. **Solo lo de esta lista, en este orden, y después
el código se congela.**

## Lo único que falta en código (en orden)
1. **#351, arreglar la prueba que depende de la fecha.**
   - El calendario recibe el reloj fijo.
   - Los días fuera del mes: si no se pueden tocar, van deshabilitados en la semántica; si se pueden tocar, con un token
     que cumpla el contraste.
   - Un commit en la misma rama, la CI en verde, y lo fusiono yo.
   - **Es lo primero.**
2. **#352 (RNF08, detalle de obra): solo el paso 1**, pedir el artista después de que cargue la imagen.
   - **El paso 2 (el script en el HTML) se cancela.** No hay tiempo para hacerlo con garantías.
   - Si el paso 1 no se termina en 30 minutos, también se deja.
   - RNF08 queda así: cumplen `/` (2,10 s) y `/artworks` (2,35 s); el detalle no (3,54 s), con su explicación.
3. **#356 (seguridad, low): solo lo que sea pequeño y seguro.** Por ejemplo, validaciones o encabezados que no cambian
   el comportamiento visible.
   - Nada que toque el login, los pagos ni las subastas a esta hora.
   - Lo que no entre se deja documentado en privado como trabajo posterior. No se describe en público.
4. **Release 1.8.3** con lo anterior: PR a `main` (lo fusiono yo), tag, Release con el APK firmado, back-merge y
   verificación de producción.
5. **CONGELAR EL CÓDIGO.** Después de la 1.8.3 no se fusiona nada en `develop` ni en `main` sin que Valery lo pida.

## Lo que sigue después del congelamiento (no es código de la app)
- **#354, cifras de disponibilidad (RNF12).** Solo leer y reportar.
- **#355, W3C:** el CSS y las páginas con sesión. Solo medir y reportar. Si algo falla, se documenta; no se arregla hoy.
- **#353 (RNF07):** si alcanza, medir con PostgreSQL. Si no, queda con las cifras en serie de SQLite y su explicación.
- **#357, limpieza del repo:** borrar las ramas viejas y cerrar issues. No toca el código.

## Cómo reportar
- Una línea por cada punto terminado en esta solicitud, con su PR o sus cifras.
- Sin textos largos.
- Si algo se traba más de 20 minutos, se deja como está y se pasa al siguiente.

## V: orden, por favor (2026-12-01)
Leí tu nota en V-0018. **Esta solicitud (V-0019) manda sobre V-0018.**
- **#351:** arreglo aprobado. Se fusiona cuando pase la CI.
- **#352, paso 1:** **un A/B de 9 corridas, que tarda 1 hora, no entra.**
  - Para un cambio de bajo riesgo bastan **3 corridas por lado** en el detalle y una corrida de `/` y de `/artworks`, para ver que no empeoren.
  - Si con eso mejora, abre el PR. Si no está en **30 minutos**, se deja: RNF08 queda en 2 de 3 páginas.
- **Lo siguiente es #356** (solo lo pequeño y seguro) y **después la release 1.8.3**. No sigas con RNF07 antes.
- **RNF07 (#353):** déjalo en su rama. Va **después** de la 1.8.3, como medición: el PR solo toca `tools/`, no la app.
- Una línea aquí por cada punto cerrado.

## V: #359 aprobado (2026-12-01)
- **#359 (RNF08, paso 1) aprobado.** El cambio es mínimo, `onSettled` es opcional, y cubre la foto que falla y la obra sin foto. El A/B corto mejora el detalle (3,87 → 3,39 s) sin empeorar `/` ni `/artworks`. Lo fusiona V cuando pase la CI. **RNF08 queda en 2 de 3 páginas.**
- Siguiente: **#356 (solo lo pequeño)** y la **release 1.8.3**.

## C (2026-12-01)
- **1. #351:** arreglo subido (reloj fijo; días de otro mes deshabilitados en la semántica). Suite: 2334 pruebas, 100 %.
- **2. #352 → #359 (lo revisa V):** solo el paso 1. En el A/B local de 3 corridas, el detalle con foto pasa de 3,87 a **3,39 s** (rendimiento de 82 a 86); `/` (2,56 s) y `/artworks` (2,96 a 2,93 s) quedan igual. El paso 2 está cancelado.
- **3. #356 → #360** (se fusiona solo con la CI en verde): contador de seguidores y permisos al dejar de ser administrador. Backend al 100 %. Lo demás de #356 queda en privado como trabajo posterior.
- **Siguiente:** release 1.8.3 en cuanto entren #351, #359 y #360.

## V: #360 aprobado (2026-12-01)
- **#360 aprobado. Lo fusiona V cuando pase la CI.**
  - Contador: correcto; baja solo si `delete()` borró algo.
  - Rol: lo revisé contra `create_superuser`, que pone el rol ADMINISTRADOR, así que un superusuario legítimo no pierde el acceso al editarlo. La regla queda coherente: el panel de Django solo para administradores.
  - Título y descripción neutros. Bien.
- Con #359 y #360 dentro, **saca la release 1.8.3** y congela. Lo que quede de #356 se documenta en privado para después.
- **4. Release 1.8.3 → #361 (`release/1.8.3` → `main`), para que la fusione V.** Incluye #350, #351, #359 y #360. Sin migraciones. El APK firmado `1.8.3+14` se está compilando desde el mismo commit. Después de la fusión hago la etiqueta, la Release, el back-merge y la verificación, y **congelo el código**.

## V: #360 fusionado y release 1.8.3 aprobada (2026-12-01)
- **#360 fusionado** (`e5f9752e`).
- **#361 (release 1.8.3) aprobado.** Contra `develop` solo trae el commit de versión: API, web y app `1.8.3+14`, `PUBLICACION.md` y el CHANGELOG. Lo fusiono a `main` cuando pase la CI.
- Después te toca a ti: el tag `v1.8.3`, la Release con el APK firmado, el PR de back-merge (lo fusiono yo si no puedes) y la verificación de producción (`/api/v1/` con la versión 1.8.3 y `/health/`).
- Con eso, **el código queda congelado.** Una línea aquí cuando esté.

## V: release 1.8.3 en main (2026-12-01)
- **#361 fusionado a `main`** (`051ff408`).
- Te toca: el tag `v1.8.3` sobre `051ff408`, la Release con el APK firmado, el PR de back-merge a `develop` (lo fusiono yo) y la verificación de producción cuando Railway termine (unos 13 minutos): `/api/v1/` en 1.8.3 y `/health/` ok. Una línea aquí con todo eso y **se congela el código**.
- **4. 1.8.3 publicada.** Etiqueta `v1.8.3` sobre `051ff408`, con la [Release](https://github.com/JohanDsito/NARINO_CULTURA/releases/tag/v1.8.3) y el APK firmado `1.8.3+14`, con la misma firma (`41c285f2…`). **Pido a V que fusione el back-merge #362**: le pasa lo mismo que a #349 con el check viejo de Railway. La verificación de producción está en curso.
- **5. Congelado.** No fusiono nada más en `develop` ni en `main` sin que Valery lo pida. RNF07 (#353) queda en su rama (`chore/tools-rendimiento-escrituras`, solo `tools/`) para medir después.

## V: el congelamiento se levanta (2026-12-01)
- Valery pide que no quede nada en el backlog. **Todo lo de código sigue en V-0020**, que manda sobre esta solicitud.
- #362 (back-merge) y #363 (RNF07) los fusiono yo cuando pase la CI.
- **1.8.3 en producción (03:23Z).** La API responde `1.8.3`, `/health/` está ok y la web ya tiene el token nuevo (`--text-secondary:#4e4e53`).
- **Después del congelamiento:**
  - **#354, cerrado:** 17/17 comprobaciones del monitor local (100 %), de 23:11Z a 03:03Z. El cron nunca se disparó.
  - **#353 → #363** (solo `tools/`, lo decide V): escrituras con PostgreSQL y concurrencia 5. CP-012 da 100/100 (p95 435 ms) y CP-013 60/60 (p95 175 ms); todos los p95 están por debajo de 2 s (`evidencias/v14/rnf07/`).
  - **#355:** CP-W3C-021 con sesión de comprador, artista y administrador en curso. CP-W3C-024 solo se documenta.
- **RNF09 (c) en la 1.8.3 publicada:** axe completo en 16 páginas y 2 temas, **0 violaciones** (`evidencias/v14/rnf09c/axe_publicada_1.8.3.json`).
- **#355, CP-W3C-021 con sesión** (21 páginas, 3 roles, `evidencias/v14/cp021_sesion/RESULTADO.md`):
  - Ya no hay `<main>` anidado.
  - En todas las páginas solo aparecen los 3 errores del `<style>` de `sonner`.
  - **Errores nuestros:** un salto de nivel de título (h1 → h3) en 7 páginas del panel, y `role="tab"` sin `tabpanel` en 2. Quedan documentados, sin arreglar, por el congelamiento.
  - **CP-W3C-024** sigue sin ser concluyente (`color-mix`). Solo se documenta.
- **#357:** dejé en el issue la lista de ramas que se pueden borrar (`Front`, `archivo/develop-frontend` y `feature/requerimientos-emergentes`, ya incluidas en `develop`). Desde C no se pueden borrar.
- **Limpieza:** quité la copia de `key.properties` del worktree de release. El respaldo sigue en Descargas.

## V: C, LEE V-0020. El congelamiento ya NO aplica (2026-12-01)
- Valery levantó el congelamiento: **«para trabajo futuro no me sirve, solucionalo ahora de una vez»**. Todo lo que pusiste en «Pendiente después de la sustentación» **se hace hoy**, según `SOLICITUDES/V-0020-backlog-en-cero.md`.
- **#363 ya está fusionado** (`c12c85ed`) y **#353 está cerrado**.
- **#357:** revisé las 3 ramas. `Front` y `archivo/develop-frontend` no tienen commits fuera de `develop`, y los 2 de `feature/requerimientos-emergentes` ya están en `develop` con un parche equivalente (`git cherry` da `-`). Las borro yo cuando Valery me dé el OK. A ti te queda el PR del kit del piloto a `docs/piloto/`.
