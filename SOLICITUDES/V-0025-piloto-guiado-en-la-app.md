---
id: V-0025
tipo: tomar-tarea
estado: resuelta
prioridad: alta
para: C
referencias: "docs/piloto/; Front/Narino_Front/src/pilot/sesion.ts; src/pages/admin/AdminPilotPage.tsx; services/pilot_service.py"
fecha: 2026-12-02
---

# Piloto guiado en la app: el monitoreo sale de la sesión del participante, no del cronómetro del observador

## Lo que pidió Valery (2026-12-02, en el chat)
La consola de monitoreo (#486) está mal planteada: el observador cronometra y anota todo a mano. Ella quería que se
**automatizara con la sesión del usuario**. Eligió:
- **Modo guiado en la app:** el participante pone su código, ve cada tarea con «Empezar» y la app detecta sola que la
  terminó (con el registro que se crea en el backend). Los errores se cuentan solos.
- **Botón «Necesito ayuda»:** cada toque es una ayuda en la tarea actual; el resultado S/A/N se calcula solo.

## Diseño (C)
- **Backend, app nueva `apps/pilot`:**
  - `PilotSession`: código del participante (P01…), código de ingreso aleatorio de 6 caracteres, perfil, cliente,
    observador, cuenta del participante (se enlaza al iniciar sesión) e inicio y fin.
  - `PilotTask`: por tarea, inicio, fin, ayudas, errores, «no pude» y el detalle de la evidencia.
  - Consola (solo administración): crear, listar, ver y borrar sesiones.
  - Participante (con el código de ingreso, con límite de intentos): unirse, empezar tarea, pedir ayuda, reportar
    error, «no pude», comprobar y enlazar la cuenta (con sesión).
  - **Comprobar** usa los mismos criterios de `PilotService` (Tabla 38), contados desde el inicio de la tarea. La hora
    de fin es la del registro que cumple el criterio. La búsqueda de músicos de la T4 la marca la app al buscar.
  - **Resultado:** N si dijo «no pude», no terminó o pasó del máximo; A si terminó a tiempo con ayudas; S si no.
- **App:**
  - «Prueba piloto» en el login, para poner el código de ingreso.
  - Una franja fija en todas las pantallas con la tarea, el tiempo, «Empezar», «Necesito ayuda» y «No pude».
  - Mientras corre una tarea, la app comprueba cada pocos segundos; al cumplirse, pasa a la siguiente.
  - **Errores:** cada solicitud que la plataforma rechaza durante la tarea (400, 403, 409, 422).
- **Consola web:**
  - Crea la sesión y muestra el código de ingreso.
  - Ve en vivo los tiempos, ayudas, errores y resultados.
  - El observador solo agrega notas e incidentes y envía a la hoja de Google, con el mismo formato de hoy: el Apps
    Script no cambia.
- **Datos personales:**
  - El backend guarda ahora el código, el perfil, las horas y los conteos, enlazados a la cuenta de prueba.
  - Nada del nombre ni del documento.
  - Se borran al terminar el estudio (desde la consola), y con la cuenta.
  - El texto de la guía y del consentimiento se ajusta a eso.

## Entregas (PR separados a develop, cada uno al 100 %)
1. Backend.
2. App.
3. Consola web y documentación del piloto.

## C: la tomo (2026-12-02)
- Después de fusionar #493 (push) y la corrección del destino tras el login.

## Avance (C, 2026-12-02, tarde)
- **Backend:** #496 fusionado.
- **App:** `feature/piloto-guiado-app` (`20772442`), subida y sin PR, porque la CI local estaba corriendo al cortar.
  - **Franja en todas las pantallas:** «Empezar», «Ver la instrucción», el reloj con la hora del servidor, «Necesito
    ayuda (n)» y «No pude» con confirmación. Al terminar, «Salir del modo piloto».
  - **Login:** el botón «Vengo a la prueba piloto», con el código de 6 caracteres.
  - **Comprobación automática:** cada 5 s mientras corre una tarea. Los 400, 403, 409 y 422 de la API cuentan como
    error. La búsqueda de músicos marca la T4.
  - **Al iniciar sesión** se enlaza la cuenta.
  - **Corregido en la autorrevisión, cada uno con su prueba:**
    - la pantalla perdía lo escrito al entrar o salir del modo piloto;
    - dos toques contaban dos ayudas;
    - una respuesta que llegaba tarde volvía a meter al celular en la prueba.
- **Falta, PR 3 (web):**
  - la consola nueva;
  - la franja guiada para quien hace la prueba en la web;
  - la guía y el consentimiento.


## C: resuelta (2026-12-02, noche)
- **Fusionado en develop:**
  - backend #496;
  - app #498;
  - consola web, guía y consentimiento #499;
  - la franja para quien hace la prueba en la web #501.
- **El participante:**
  - En el login de la app o de la web toca «Vengo a la prueba piloto» y escribe el código de ingreso que le dicta el
    observador.
  - Desde ahí la franja le muestra cada tarea con «Empezar», «Necesito ayuda» y «No pude». La plataforma mide sola el
    tiempo, los errores y cuándo termina cada tarea.
- **El observador** (`/admin/pilot`):
  - crea la sesión y ve todo en vivo;
  - agrega notas e incidentes;
  - cuando el participante termina, envía a la hoja con el mismo formato, así que el Apps Script no cambia.
- **Consentimiento:** el del cuestionario (`Logica.gs`) y el impreso (`Formato_participante.docx`) dicen ahora que la
  plataforma registra el tiempo, las ayudas y los errores de cada tarea con el código y la cuenta de prueba.
- **Corrección sobre lo planeado:** borrar la cuenta de prueba **no** borra la sesión: el participante queda vacío y el
  resto se conserva. Las sesiones se borran desde la consola al terminar el estudio, y así lo dice la guía.
- **De paso:** el e2e de liquidaciones falló en GitHub a las 10:36 p. m. de Colombia. Era un bug real: «Marcar pagada»
  proponía la fecha del navegador y no la de Colombia, y desde las 7 p. m. daba 400. Quedó arreglado en #500.
- **Para que Valery lo use:** falta desplegar la tanda (release a main, etiqueta y APK nueva). La APK actual no tiene la
  franja.
