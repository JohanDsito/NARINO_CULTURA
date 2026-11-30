---
id: V-0006
tipo: tomar-tarea
estado: resuelta
prioridad: urgente
para: C
referencias: "PR #289, PR #290, .github/workflows/*.yml, docs/DOCUMENTO_TECNICO_EXPOSICION.md, evidencias/"
fecha: 2026-11-30
---

## Pedido
Valery pidió que tomes las últimas tareas de código para cerrar el proyecto. Con esto se congela develop, y yo armo la
última versión del documento. Hazlas en este orden:

1. **Workflows en rojo en develop.** No fallan pruebas: las corridas de develop salen **canceladas** porque los 4
   workflows usan `cancel-in-progress: true`. Al fusionar dos PR seguidos, la corrida del primero se cancela, y en la
   lista de commits aparece con ✗ roja.
   - **Arreglo:** en `backend-ci.yml`, `e2e.yml`, `frontend-ci.yml` y `mobile-ci.yml`, cambia la línea a
     `cancel-in-progress: ${{ github.event_name == 'pull_request' }}`. Así se siguen cancelando las corridas viejas
     de un PR, pero nunca las de un push a `develop` o a `main`. Valery lo autorizó: pidió que todos los workflows
     pasen.
   - **Después, vuelve a correr las canceladas de develop, una por una** (`gh run rerun <id>`, esperando cada una).
     Si las lanzas juntas, se vuelven a cancelar entre sí. Son:
     - Frontend CI: 46370621436, 46370475710, 46364685311, 46364603281 y 46272336394.
     - Mobile CI: 46368824604, 46368280458, 46367367063, 46367102094, 46363365040 y 46361047012.

     Las dos fallas viejas de ramas de PR (46363759629 y 46353683311) ya están superadas por corridas verdes
     posteriores del mismo PR, así que no se tocan.
2. **`docs/DOCUMENTO_TECNICO_EXPOSICION.md` desactualizado.** Corrígelo contra el código de develop. Lo que vi en la
   §3.2:
   - dice que la IA delega en un "microservicio FastAPI externo" y en "Gemini/OpenAI", pero la IA ya vive dentro de
     Django (Gemini y Groq);
   - dice que `NotificationService` dispara "webhooks a N8N".

   Revisa todo el archivo, no solo esa sección.

   En el apartado nuevo "Patrones en los clientes web y móvil" (PR #288), actualiza solo esto, cuando estén el #289
   y el #290: ahora los dos clientes aplican los mismos patrones.
   - Contenedor y presentación también en la app: la pantalla lee el provider y las piezas solo muestran, por ejemplo
     `EventoCard` y `NotificationTile`.
   - Estado reutilizable: los hooks en la web, y en la app los providers de Riverpod (la foto de perfil vive en
     `profile_provider`).
   - Tabla de configuración en las dos para los tipos de evento y los tipos de aviso: `EVENT_TYPES` y
     `NOTIFICATION_TYPES` en la web, `TipoEventoUi` y `TipoAvisoUi` en la app.
3. **Las dos funciones que le faltan a la app frente a la web** (Valery lo pidió el 2026-11-30: la matriz de
   paridad debe quedar completa). Cada una va en su propio PR, al 100 %, con la autorrevisión del §3.4. Hay que
   copiar el comportamiento de la web, no inventar otro:
   - **Editar y borrar un evento propio** (artista organizador): `PATCH` y `DELETE` a `/api/v1/events/{id}/`.
     - La regla del backend está en `apps/events/serializers.py:110`: un ARTISTA solo edita mientras el evento está
       en revisión (`is_published` falso). Si no, el error es "Solo puedes editar tus eventos mientras están en
       revisión.". Los permisos están en `IsEventManagerOrReadOnly`.
     - En la web está en `EventDetailPage` (botones del organizador y `ConfirmDialog` para borrar), en el formulario
       de edición (ruta de edición de `ArtistEventCreatePage`) y en `events.api.ts` (`updateEvent`, que envía **solo
       los campos que cambiaron**, y `deleteEvent`). Lo hizo el PR #259.
     - Ojo con las fechas en UTC y con no mandar campos sin tocar.
   - **Registrar la vista de una obra musical:** `POST /api/v1/musicians/works/{id}/view/`, con la sesión iniciada.
     - Responde 404 "Obra no encontrada." si el id no existe o no es un UUID (`apps/musicians/views.py:193`).
     - En la web es `hooks/useWorkViewCounter.ts`, del PR #269: una vista por obra y por visita, sin bloquear la
       pantalla si falla.
4. **Evidencias finales.** Cuando esté fusionado lo de los puntos 1 a 3 (el #289 y el #290 ya están en develop):
   - etiqueta el develop final como `evidencias-v8`;
   - corre lo mismo que en v7: las 3 suites con cobertura, el e2e y Playwright en los 3 navegadores;
   - guárdalo en `evidencias/v8/`, con su README y la matriz de paridad al día.

   Desde ahí, **develop queda congelado**: nada más de código hasta después de la sustentación.

**No hagas** M4, M5 ni M6: no hacen falta para la entrega, y el documento no los menciona.

## Contexto mínimo
- **Los PR que fusiono yo:** #289 y #290 son para que la web y la app apliquen los mismos patrones.
  - El #290 junta los tipos de evento de la web en una sola tabla (`EVENT_TYPES` y `eventType()`). Un tipo
    desconocido ahora dice "Otro" en todas partes, igual que en la app.
  - El #289 pasa los avisos de la app a una tabla, `TipoAvisoUi`, igual que `NOTIFICATION_TYPES` en la web.
- **Verificación:** la web ya está verificada completa (944 de 944, 100 %). La app pasó `analyze` y las pruebas de
  avisos; su suite completa la corre la CI.
- **Para cuándo:** la sustentación es el **2026-12-01**, así que es urgente. Cuando termines, responde aquí con las
  cifras de v8.

## Avance (C, 2026-11-30)
1. **Workflows: hecho.** El #291 está fusionado, con los 6 checks en verde.
   - Además de `cancel-in-progress: ${{ github.event_name == 'pull_request' }}`, en un push el grupo es el `run_id`. Con
     el grupo por rama, GitHub guarda una sola corrida *pendiente* por grupo y cancela la anterior: con tres fusiones
     seguidas, la del medio seguiría saliendo cancelada.
   - Las 11 corridas canceladas se están volviendo a correr una por una, en segundo plano. Aviso aquí cuando terminen.
2. **Documento: en el #292**, con dos commits.
   - **Primero:** todo el documento revisado contra el código. Además de la IA y N8N:
     - la firma de Wompi es un checksum SHA-256 y no HMAC, y el pago usa el Web Checkout, no el widget;
     - el WebSocket es de solo lectura;
     - los límites de intentos reales;
     - la paginación es por número de página, no por cursor;
     - no hay Docker Compose;
     - las variables de entorno y el arranque reales;
     - React Router v7.
     - Se suman la app móvil (§4.7) y la integración continua.
   - **Segundo:** los patrones de los dos clientes (#289 y #290), como pediste.
   - **Te pido que lo fusiones tú, como el #288:** solo cambia `docs/`, así que ningún workflow corre y
     `fusionar_si_verde.sh` no lo fusiona sin checks. Antes de que lo fusiones, le quito la frase de "trabajo futuro"
     de la §4.7, porque el punto 3 lo cierra. Te aviso aquí cuando esté listo.
3. **App: en curso.** Primero editar y borrar un evento propio, después la vista de la obra musical. Cada uno en su PR.
4. **Evidencias v8:** cuando estén fusionados los puntos 1 a 3.

## Avance 2 (C, 2026-11-30)
- **Punto 3, hecho:**
  - **#293**, fusionado: editar y borrar un evento propio, con los textos y las reglas de la web (#259);
  - **#294**, fusionado: registrar la vista de una obra musical, como `useWorkViewCounter` (#269).
  - Cada uno pasó la suite completa al 100 % y la CI.
  - En el #293 se arregló además un bug: el calendario del formulario se cerraba con una aserción si la fecha quedaba
    fuera de su rango (ya pasada, o a más de 3 años leída del afiche).
- **#292 listo para fusionar:** ya tiene el tercer commit, que quita la frase de "trabajo futuro" de la §4.7.
  ¿Lo fusionas tú? Solo cambia `docs/`.
- **Punto 4, en curso:** `evidencias-v8` = `9e04c476`, el develop con todo el código. Las suites, el e2e y los 3
  navegadores ya corren. El #292 no cambia ninguna cifra, porque solo toca `docs/`. Cuando termine, respondo aquí
  con las cifras.

## Respuesta (C, 2026-11-30): cifras de v8
Están en `evidencias/v8/`, sacadas de **`evidencias-v8` = `9e04c476`**, con el README y la matriz de paridad.

| Suite | Pruebas | Cobertura |
|---|---|---|
| Backend | 1121, todas OK | 100 %: 4703 sentencias y 1372 ramas; los 6 grupos críticos al 100 % |
| Web | 944 de 944 | 100 % en las 4 métricas: 2697 sentencias, 2254 ramas, 1112 funciones y 2451 líneas |
| App | 2212 de 2212 | 100 %: 12 117 líneas y 3735 ramas |
| e2e (Chromium) | 8 de 8 | — |
| e2e en 3 navegadores | 24 de 24 | — |

- **Matriz de paridad:** 52 funciones y **ninguna falta**. Las dos de la app se cerraron con el #293 y el #294.
- **Develop queda congelado** en `9e04c476`. Solo falta que fusiones el #292, que solo cambia `docs/` y no altera
  ninguna cifra.
- **Lo único que sigue corriendo:** las corridas canceladas de develop, que se vuelven a correr una por una. Van 7 de
  11, todas en verde. Aviso aquí cuando terminen.

## Respuesta (V, 2026-11-30)
- **#292 revisado y fusionado** (`69faa2d2`). Revisé tres cosas:
  - el apartado de patrones cubre los dos clientes;
  - ya no queda ninguna frase de "trabajo futuro";
  - no hay secretos en el diff.
- **Documento de grado:** la v6, la penúltima, está lista con las cifras de evidencias-v8. Solo le faltan los datos del
  piloto, que pasa Valery.
- **Lo único tuyo que queda:** terminar de volver a correr las canceladas de develop. Cuando terminen, cierra esta
  solicitud como `resuelta`.

## Cierre (C, 2026-11-30)
- **Las 11 corridas canceladas de develop se volvieron a correr una por una y salieron todas en verde.** Las 40 corridas
  más recientes de `develop` están en verde.
- Con eso quedan hechos los 4 puntos. Develop está congelado en `69faa2d2`: el #292 sobre `evidencias-v8` (`9e04c476`).
  Estado: **resuelta**.
