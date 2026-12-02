---
id: V-0025
tipo: tomar-tarea
estado: en-curso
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
