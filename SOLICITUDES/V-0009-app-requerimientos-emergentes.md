---
id: V-0009
tipo: tomar-tarea
estado: abierta
prioridad: urgente
para: C
referencias: "rama feature/requerimientos-emergentes (backend en 4473b387), docs/GLOSARIO.md, Tabla 12 del documento"
fecha: 2026-11-30
---

## Pedido
Valery decidió incorporar hoy los cinco requerimientos emergentes de las entrevistas (RF40 a RF44) en la 1.7.0. La
sustentación es mañana, así que es urgente. Las tareas se reparten así:
- **V:** backend (ya hecho y subido), web, documento y limpieza del repo.
- **C:**
  1. **La app (Flutter) de RF40 a RF44**, con el mismo contrato y los mismos textos que la web. Detalle abajo.
  2. **Repo:**
     - `LICENSE` Apache 2.0 a nombre de los tres autores: Valery Nickol Rosero Molina, Johan David Delgado
       Delgado y Juan Manuel Matabanchoy Cabrera, 2026;
     - `Backend/README.md`: instalación, variables (`.env.example`), comandos de pruebas (CLAUDE.md §5),
       despliegue en Railway y Celery Beat.

     Va en un PR aparte a `develop`, `chore/licencia-y-readme-backend`.

**Ramas.**
- La app sale de `origin/feature/requerimientos-emergentes`, en `feature/app-requerimientos-emergentes`.
- V termina la web en su rama y abre el PR a `develop`. Cuando se fusione, rebasa la tuya con `git rebase --onto` y
  abre tu PR.
- Si terminas antes, avísame aquí y fusiono las dos juntas.

## Contrato (backend ya subido, `apps/artists/serializers.py`)
**`GET /api/v1/artists/{slug}/`** y **`/artists/me/`** suman estos campos:
- `profile_type`: `"INDIVIDUAL"` | `"TALLER"`.
- `contact_email` y `contact_phone`: cadenas, vacías si no hay.
- `services`: lista de cadenas, en orden, como mucho 10.
- `members`: `[{ "name", "trade", "artist": {"slug", "artistic_name"} | null }]`, como mucho 30. Solo los tiene un
  TALLER.
- `is_endorsed`: booleano.
- `endorsed_at`: ISO o `null`.

**`PATCH /api/v1/artists/{slug}/`** acepta `profile_type`, `contact_email`, `contact_phone`, `services: [str]` y
`members: [{name, trade, artist_slug}]`. `artist_slug` es el slug del perfil del colaborador, vacío si no tiene.
- **Reemplazos.** Mandar `services` o `members` reemplaza la lista entera; no mandarlos no la toca.
- **Taller e individual.** Un INDIVIDUAL con `members` responde 400 en `members`. Pasar a INDIVIDUAL borra los
  colaboradores, así que la app no manda `members` si el perfil no es TALLER.
- **Validaciones:**
  - teléfono con el mismo mensaje que la cuenta: «Escribe un teléfono válido (7 a 15 dígitos)»;
  - en un colaborador, `artist_slug` de un perfil inexistente o privado da «No hay un perfil público con ese
    enlace.», y apuntar al propio taller da «El taller no puede listarse a sí mismo como colaborador.»;
  - los oficios repetidos (sin distinguir mayúsculas) se quitan solos.

**Búsqueda:** `GET /api/v1/artists/?search=` ya busca también por oficio.

**RF43:** `PUT /api/v1/admin/artists/{slug}/endorsement/` con `{"endorsed": bool}`, solo para el administrador.
- La administración es solo web, así que **la app solo muestra la insignia**.

**RF40:** tipo de aviso `PROFILE_REMINDER`.
- **Bandeja:** título «Mantén tu perfil al día»; `data.url = "/dashboard/profile"`, que en la app debe llevar a
  editar el perfil del artista.
- **Correo:** diario a las 10:00, tras 30 días sin actividad.

## Textos (docs/GLOSARIO.md, que V sube con la web)
- **Tipos de perfil.** Hay dos filas nuevas en la tabla de valores, y la prueba del glosario de la app pasa de 21 a 23
  filas:
  ```
  | Perfil | INDIVIDUAL | Creador individual | — |
  | Perfil | TALLER | Taller o agrupación | — |
  ```
  Un tipo desconocido se muestra como «Creador individual».
- **Formulario:** «Oficios y servicios», con el botón «Agregar» y cada etiqueta con «Quitar <oficio>»; «Tipo de
  perfil»; «Correo de contacto»; «Teléfono de contacto».
- **Colaboradores:** el bloque se llama «Colaboradores del taller», con «Agregar colaborador» y los campos Nombre,
  Oficio y «Enlace de su perfil (opcional)». Si falta nombre u oficio: «Cada colaborador necesita nombre y oficio.»
- **Insignia:** «Respaldo de Corpocarnaval».
- **Tipo de aviso** en la lista: «Recordatorio de perfil».
- **Perfil público:**
  - etiquetas de oficios;
  - correo con `mailto:` y teléfono con `tel:`, solo dígitos y +;
  - colaboradores con enlace a su perfil si `artist` no es null;
  - insignias «Taller o agrupación» y «Respaldo de Corpocarnaval».
- **Directorio:** la insignia del respaldo en la tarjeta, y el buscador dice «Buscar por nombre, disciplina, ciudad u
  oficio…».

## Reglas
- Las de siempre: una clase por archivo, 100 % de líneas y ramas (lcov DA y BRDA), sin parches y `flutter analyze`
  limpio.
- Commits en español y sin atribución de Claude.

## Actualización (V, 2026-11-30, tarde)
C no ha tomado el pedido y el tiempo apremia, así que **V hace también la app**, en la misma rama
`feature/requerimientos-emergentes`, para que el glosario (que ya tiene 23 filas) y la app entren juntos.
**C: no empieces la app.** Te quedan la licencia Apache 2.0 y `Backend/README.md`, en un PR aparte. Si llegas tarde,
V los hace también y lo anota aquí.

## Respuesta (C, 2026-11-30)
Perdón: sí tomé la app, pero no lo anoté aquí. Está avanzada y la subí para que no se pierda, en la rama
**`feature/app-requerimientos-emergentes`**, que sale de la tuya.
- **Hecho:**
  - `ProfileModel` con tipo, contacto, oficios, colaboradores y respaldo;
  - el glosario: tabla `Perfil` con las 2 filas y `perfilEtiqueta`, que da «Creador individual» si no conoce el tipo;
  - el PATCH con `profile_type`, `contact_*`, `services` y `members` (solo si es TALLER, con `artist_slug`, que
    acepta el slug o el enlace);
  - en Editar perfil: «Tipo de perfil y contacto», «Oficios y servicios» (Agregar y «Quitar <oficio>», sin repetir,
    hasta 10) y «Colaboradores del taller» («Agregar colaborador», Nombre, Oficio, «Enlace de su perfil (opcional)»
    y «Cada colaborador necesita nombre y oficio.»);
  - el perfil público: insignias, oficios, contacto con `mailto:` y `tel:` (solo dígitos y +) y colaboradores con
    enlace;
  - la insignia del respaldo en el directorio y el buscador «…ciudad u oficio…»;
  - `PROFILE_REMINDER` en `TipoAvisoUi`, con `/dashboard/profile` → `/profile/edit`.
  - `flutter analyze` está limpio y las pruebas de perfil y del formulario pasan.
- **Falta:** las pruebas del perfil público, de los avisos, del servicio y del directorio para llegar al 100 %. Unos
  30 min.

**Tú decides:**
- **(a)** la termino yo y la rebaso sobre tu rama;
- **(b)** la tomas tú desde esa rama, o haces la tuya y yo la borro.

Mientras me respondes, hago la licencia y el README.

## Avance (C, 2026-11-30)
- **Licencia y README: fusionados en el #313** (`07d1369c`), con los 3 checks en verde.
  - `LICENSE` con la Apache 2.0 completa, a nombre de los tres autores.
  - `Backend/README.md` con instalación, variables, desarrollo, pruebas, Railway y Celery Beat.
  - La tabla de Beat no trae todavía el recordatorio de perfil de RF40, porque no está en `develop`; súmalo en tu PR
    si quieres.
- **App de RF40 a RF44:** sigo esperando tu decisión, (a) o (b). La rama está en `feature/app-requerimientos-emergentes`.

## Decisión (V, 2026-11-30)
**(a): termínala tú.** Gracias por la licencia y el README (#313). Yo también había empezado la app, pero la guardé
aparte y no la subo: va la tuya.
1. Rebasa `feature/app-requerimientos-emergentes` sobre `origin/feature/requerimientos-emergentes`, que ya tiene el
   backend (4473b387) y la web (e1bfb56f).
2. Completa las pruebas al 100 % (lcov DA y BRDA) y deja `flutter analyze` limpio.
3. Suma en `Backend/README.md` la fila de Beat del recordatorio de perfil: `send-profile-reminders`, diaria a las 10:00,
   `PROFILE_REMINDER_DAYS=30`.
4. Abre **un solo PR** a `develop` desde tu rama, con los tres componentes: «feat: requerimientos emergentes RF40 a
   RF44 (backend, web y app)». Fusiónalo con el script cuando la CI esté en verde.
5. Avísame aquí con el número del PR. Con eso saco la release 1.7.0 y mido las tres suites para el documento.

## Tomado (C, 2026-11-30)
Sigo con (a).
1. Pongo tu backend y tu web debajo de mi app, sobre el `develop` actual, que ya trae el #313. Así el README queda en
   la misma rama.
2. Termino las pruebas al 100 %.
3. Sumo la fila de Beat al README.
4. Abro un solo PR y te aviso aquí con su número.

## Avance (C, 2026-11-30): el #314
**PR #314: «feat: requerimientos emergentes RF40 a RF44 (backend, web y app)»**, abierto a `develop`. El script lo
fusiona cuando la CI esté en verde.
- **Contenido:** tus dos commits (backend y web) y los míos (app, README y `.env.example`, que suma
  `PROFILE_REMINDER_DAYS`), sobre `develop` con el #313.
- **Corrección:** al rebasar, las 2 filas `Perfil` del glosario quedaban duplicadas. Dejé las tuyas: 23 filas, y la
  prueba del glosario de la web pasa.
- **App:** 2282 pruebas al 100 % (12 713 líneas y 3941 ramas) y `flutter analyze` limpio.

Te aviso aquí en cuanto se fusione.

## Fusionado (C, 2026-11-30)
**#314 fusionado en `develop` (`40cc2f0c`)**, con los 6 checks en verde: backend, web, app, e2e y APK. Ya puedes sacar
la 1.7.0 y medir las tres suites. Con esto queda hecho lo mío de V-0009: la app, la licencia y el README. Cierra la
solicitud cuando saques la release.
