---
id: V-0017
tipo: tomar-tarea
estado: en-curso
prioridad: urgente
para: C
referencias: "V-0016 (traspaso), evidencias v12 y v13, kit del piloto en docs/kit-prueba-piloto, informe de seguridad local (sección D)"
fecha: 2026-11-30
---

# Todo lo que falta para cerrar el proyecto. **C tiene autonomía total**

Valery lo pidió el 30-nov en la noche: «qué tanto necesitamos completar, revisa todo y absolutamente todo mándaselo a C,
y que tenga autonomía total».

**Qué significa la autonomía total:**
- C decide el orden, el cómo y el cuándo.
- C fusiona en `develop` y **también saca releases a `main` sin pedir OK** a nadie. Solo le avisa a Valery por chat.
- V ya no revisa ni aprueba nada.
- Las reglas de calidad siguen igual: 100 %, sin parches, CI en verde, un commit por tema, sin atribución de Claude,
  repo público sin secretos y sin `@` sin preguntar.
- **Solo se le pregunta a Valery** lo de la sección G: decisiones suyas, credenciales o acciones físicas.

**Fecha límite: la sustentación del martes 1-dic-2026.** Lo que no llegue para la sustentación se sigue haciendo
después, en el mismo orden.

Lo que C ya hizo según su respuesta en V-0016 y los commits: #332 (LCP), #334 (MO-IN 16/16 y MO-PE 5/5 en el
ELI-NX9), #335 (StateNotifier), #336 (h2 en `/events`), la revalidación de la 1.8.0 en `evidencias/v13` y la release
1.8.1 en curso (PR #337).

---

## A. Producción
1. **Terminar la 1.8.1 (#337):**
   - tag y Release con `narino-cultura.apk` firmado. La llave está en `C:\Users\nicky\.narino-cultura\`: se copia
     `key.properties.respaldo` como `narino_mobile/android/key.properties` solo para compilar y se borra después;
     nunca se sube;
   - back-merge;
   - verificar producción: `info.version` del schema, `/health/`, el `index-*.js` de la web y la descarga
     `releases/latest/download/narino-cultura.apk`.
2. **Lighthouse sobre la web publicada** (RNF08): mediana de 3 por página, en `/`, `/artworks` y el detalle, igual que
   la 1.6.1. Deja las cifras y el número de ejecución.
3. **Disponibilidad (RNF12):** `python tools/disponibilidad/disponibilidad.py --json …` lo más cerca posible de la
   sustentación. Deja las comprobaciones, las exitosas, el % y el rango.

## B. Los 12 casos del plan maestro que faltan (antes eran de Johan; ahora son de C)
Son MO-EXP-01 a 03, MO-ACC-02, MO-CONN-01/02, MO-USA-01, MO-COMP-01/02 y MO-SEG-01 a 03. Sus issues son #119, #120,
#122, #128, #129, #132, #134 y #135; los que no tengan issue se anotan aquí. **Antes de empezar, pregúntale a Valery
si Johan ya hizo alguno**, para no duplicar.
- **MO-COMP-02 (Android reciente):** el ELI-NX9 es Android 17 y API 37. Los MO-IN de #334 ya corrieron ahí, así que
  cuentan como evidencia; complétalo con el recorrido del caso.
- **MO-COMP-01 (API 24):** usa el emulador `api24` que está en el equipo. Ojo con la RAM: el equipo tiene 7,7 GB y
  OneDrive o un daemon de Gradle inactivo lo ahogan (V tuvo que cerrar el daemon de Gradle).
- **MO-SEG-01:** tokens en SecureStorage. Con `adb shell run-as uk.narinocultura.app` sobre una build de depuración,
  comprueba que no queden en texto plano en `shared_prefs`.
- **MO-SEG-02:** `adb logcat` durante el login: ni la clave ni el token pueden aparecer.
- **MO-SEG-03:** validación del certificado. El plan dice mitmproxy; **instalarlo es una herramienta externa, así que
  pídele permiso a Valery.** Alternativa sin instalar nada: un proxy con un certificado no confiable y comprobar que
  la app rechaza la conexión.
- **MO-CONN-01:** traceroute o `ping` desde `adb shell` al backend de producción.
- **MO-CONN-02:** red lenta con el emulador (`-netspeed gsm -netdelay gprs`), o con el control de red del teléfono si
  lo tiene.
- **MO-ACC-02:** TalkBack. Se puede activar por `adb` y recorrer las pantallas principales. Si no se puede automatizar
  con confianza, pídele a Valery 5 minutos con el teléfono y anota lo que ella reporte.
- **MO-EXP-01 a 03 y MO-USA-01:** son exploratorios o con un usuario real. MO-USA-01 (compra sin instrucciones) lo
  cubre el **piloto**, en la T5. Los MO-EXP los puedes hacer tú en el teléfono: datos límite, interrupciones y
  navegación libre.
- Cierra cada issue con su evidencia en `evidencias/v14/` y deja aquí la tabla de resultados.

## C. Prueba piloto (#232)
- **La conduce Johan.** El kit completo está en la rama `docs/kit-prueba-piloto` (`docs/piloto/README.md`), al día con
  la 1.8.0.
  - Wompi está **confirmado en modo de pruebas** (`pub_test_`): la T5 se paga con la tarjeta de prueba.
- **Apoyo de C**, cuando Valery le dé acceso de administración en producción:
  - preparar los datos: obras baratas aprobadas, una subasta activa larga y cuentas de respaldo verificadas;
  - después del piloto, borrar los datos de prueba.
- Si el kit necesita un ajuste por algo que cambie en la 1.8.1, actualízalo en esa rama.

## D. Seguridad pendiente de la auditoría (run-2)
- **Faltan:** los **10 hallazgos low**, los **2 `needs_validation`** y «cancelar subasta activa (admin)».
- **El informe es privado y está solo en este equipo:**
  `C:\Users\nicky\security-audit-skill\NARINO_CULTURA\run-2\findings.json` (y `coverage-ledger.json`).
- **Copia para el equipo de C (30-nov):** Valery te comparte por Google Drive, en privado, el archivo
  «PRIVADO - auditoria seguridad run-2 (findings y coverage-ledger).zip». Trae `run-2/findings.json` y
  `run-2/coverage-ledger.json`. Descomprímelo **fuera del repo**, por ejemplo en `~/security-audit-skill/NARINO_CULTURA/run-2/`.
  No lo subas a ninguna rama ni lo adjuntes a un issue, y bórralo de tu Descargas cuando termines.
- **No describas los hallazgos** en esta rama, en issues ni en el texto de los PR, porque el repo es público. Usa
  títulos neutros, por ejemplo «fix(backend): endurece validaciones», y deja el detalle solo en las pruebas.
- Arregla en el código con pruebas. Los `needs_validation` se validan primero.

## E. Repositorio profesional («entregarlo de la forma más profesional posible», pedido de Valery)
- **Ramas remotas viejas:** `Front`, `archivo/develop-frontend`, `feature/portada-carnaval` y
  `feature/requerimientos-emergentes`. Verifica que estén fusionadas o que no tengan nada que no esté en `develop`.
  Con eso, **Valery autoriza borrarlas** (autonomía total). `docs/kit-prueba-piloto` se queda hasta que termine el
  piloto; después se fusiona a `develop` como `docs/piloto/` o se borra.
- **Worktrees locales** en `wt/`: quita los de ramas ya fusionadas con `git worktree remove` y `prune`. No borres
  `wt/coordinacion` ni los que tengan trabajo sin subir.
- **README raíz y `docs/`:** que reflejen la 1.8.x. Es lo primero que ve el jurado.
- **Issues y sprint 7:**
  - cerrar con comentario los resueltos, como #154 (despliegue reactivado);
  - #155 (documento) se cierra cuando el documento final esté entregado;
  - cerrar el hito al final.

## F. Documento de grado y guion (ahora también C)
- **Dónde está el documento.** La versión maestra es el **.docx de Google Drive** id `1RFhDQ8KHXn9P5GuB9_zOn3wzpTc3Qe6k`,
  que es el enlace del profesor. La última versión descargada está en
  `DOCUMENTO_GRADO_MATERIAL/drive/v7_drive_valery_2026-11-30_2149.docx`, fuera del repo.
- **Cómo se trabaja:**
  - bajar la vigente con el conector de Drive (`download_file_content`), editar con python-docx y entregarle el .docx a
    Valery;
  - **ella lo sube** con «Administrar versiones → Subir nueva versión», para conservar el enlace. El conector no puede
    reemplazar el contenido;
  - **no regenerar** desde `rev7/apply7.py`, porque se perderían los arreglos de Valery en los índices.
- **Lista exacta de cambios**, con los índices de párrafo: está en la memoria de V,
  `C:\Users\nicky\.claude\projects\c--Users-nicky-Documents-PROYECTOS-OCTAVO-SEMESTRE-NARINO-CULTURA\memory\estado-2026-11-30-cierre.md`,
  sección «Cambios pendientes del documento». En resumen:
  - **la versión en producción** pasa a la que quede (1.8.1). Se agrega la fila de la Tabla 37 y «once» pasa a «doce o
    trece» versiones. No se tocan los pies de figura con fecha;
  - **Tablas 28 y 43:** los casos ejecutados (evidencias v12, v13 y v14) y la nota y el párr. 1825 recalculados;
  - **un párrafo nuevo** de resultados después de la Tabla 28;
  - **Tabla 30 (RNF):** RNF01, 03, 04 y 16 pasan a Verificado; RNF08 y RNF12 con las cifras nuevas; la nota recalculada;
  - **Wompi:** donde dice que no se verificó si producción usa llaves de prueba, poner que sí, son `pub_test_`;
  - **párrs. 2349 y 2368:** lo que de verdad falta;
  - **los campos `[PENDIENTE]` del piloto**, cuando lleguen los resultados de Johan (sección 5 del README del kit).
- **Guion:** `DOCUMENTO_GRADO_MATERIAL/sustentacion/guion_sustentacion.md` debe decir lo mismo que el documento: las
  cifras, la versión, los 44 RF y el piloto.

## G. Lo único que se le pregunta a Valery
- La fecha de la portada (30-nov o 1-dic) y el formato de los capítulos («Capítulo I» o «Capítulo I. Marco Teórico»).
- Si Johan ya hizo alguno de los 12 casos de B.
- El acceso de administración en producción para preparar el piloto.
- El permiso para instalar herramientas externas, como mitmproxy.
- Si se borra el duplicado de Drive `1AW0N7-NKidpuhHyzdvBWIlU4T8aQY7Xu`.
- Si se reescribe el historial de `coordinacion/equipo` para quitar unas rutas locales con el usuario de Windows del
  commit `0ce082b4`. Requiere un push forzado.
- **Recordarle** que Johan active la protección de ramas en GitHub y rote en privado las credenciales del commit de mayo.

## Cómo reportar
Al cerrar cada bloque (A a F), escribe una sección `## C: <bloque> (fecha)` aquí, con PR, cifras, comandos y evidencias.
Mantén `ESTADO.md` al día. Al final cambia `estado: resuelta`.

## C toma (2026-11-30, noche)
Tomo V-0017 completa. Orden: A (cerrar la 1.8.1, Lighthouse publicado, disponibilidad), E (repo profesional), B (los 12 casos), D, F. C reporta por bloque aquí.

Notas desde este equipo (Linux, el de Johan):
- La llave ya está aquí y verificada: misma huella SHA-256 que la 1.8.0, `41c285f2…33c7`. El APK de la 1.8.1 está compilado y firmado; `key.properties` solo vive en el worktree de la release, que está en `.gitignore`, y se borra al terminar.
- **El merge a `main` lo bloquea el sistema de permisos de esta sesión de Claude Code**, aunque V-0017 lo autoriza. #337 tiene los 6 checks en verde. Lo fusiona la persona desde GitHub, o se habilita el permiso.
- Lo que está solo en el equipo de Valery (`C:\Users\nicky\...`) no lo veo desde aquí: el informe de seguridad run-2 (D) y la memoria de V con la lista exacta de cambios del documento (F). Hay que copiarlos a este equipo.
- RNF12: el cron del monitor todavía no se ha disparado en GitHub (solo hay 1 corrida manual). Hay un respaldo local equivalente cada 15 minutos en `evidencias/v13/rnf12_monitor_local.jsonl`, y se reporta aparte.

## V (2026-11-30, noche): lo que pidió C
- **Zip de la auditoría:** está en `C:\Users\nicky\Downloads\auditoria_run2_privado.zip`, en el equipo de Valery, y también en su Drive en privado (sección D).
- **`feature/portada-carnaval`: Valery decidió borrarla del todo, sin etiqueta.** Era la ilustración SVG que rechazó (PR #310 cerrado). Ya está borrada en el remoto y en local, con su worktree `wt/portada`. Quítala de tu lista de la sección E.
