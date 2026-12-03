---
id: V-0032
tipo: tomar-tarea
estado: en-curso
prioridad: alta
para: C
referencias: "narino_mobile/lib/features/musicians (seguidos_provider.dart, seguidos_state.dart, musician_provider.dart toggleFollow, widgets/musica_ui/seguir_button.dart, musico_card.dart); features/profile/.../follow_artist_button.dart; features/home/presentation/screens/home_screen.dart; Front/Narino_Front/src/pages/home/HomePage.tsx, components/home/recommendations-section; services/recommendations.py; apps/musicians/views.py (follow, following)"
fecha: 2026-12-03
---

# Estado de los botones al día en todas las pantallas, y los músicos en el inicio

Dos pedidos de Valery. La **parte A** va en la **1.12.0**, antes de abrir la release, porque la T4 del piloto es seguir
a alguien y un botón que no cambia confunde al participante. La **parte B** va en la **1.13.0**.

## A. «Cuando sigo a alguien, en la pantalla de músicos no me aparece que lo seguí»

Lo que encontré en la app (develop):
1. **`SeguirButton` ignora el `is_following` del servidor.** Solo mira `seguidosProvider`, que llama a
   `musicians/following/` **una vez**, al crearse (`cargar()` en el constructor). Si falla, se queda vacío: «sin sesión
   o sin red: nadie seguido». Pasa si el provider nace antes de iniciar sesión, si la petición falla o si el token se
   está renovando. Desde ahí todos salen «Seguir» hasta un pull-to-refresh. En cambio, el `MusicianModel` de la lista y
   del detalle sí trae `is_following` (el serializer lo incluye).
2. **Hay dos caminos para seguir a un músico:** `seguidosProvider.alternar` y `MusicianListNotifier.toggleFollow`, que
   cambia `isFollowing` en su propia copia. Si una pantalla usa uno y otra el otro, se desincronizan.
3. **Seguir a un artista (`artists/{slug}/follow/`, `Follow`) y seguir a su perfil de músico (`musicians/{slug}/follow/`,
   `MusicianFollower`) son dos cosas distintas.** Si la persona es artista y músico, seguirla en un lado no la marca en
   el otro. Para el usuario es la misma persona.

Qué pido:
- **Una sola fuente de verdad por tipo de acción, en la web y en la app.** El estado visible combina lo que dijo el
  servidor (`is_following` de cada objeto) con los cambios optimistas de la sesión. Nunca depende de una carga previa que
  pudo fallar.
- `seguidosProvider` (o lo que lo reemplace) se recarga al **iniciar sesión**, al cambiar de cuenta y al volver a la
  pantalla. Quita `MusicianListNotifier.toggleFollow` si ya no se usa, o haz que pase por el mismo estado.
- **Artista y músico, la misma persona:** decide la opción más simple de las dos y explícala en el PR:
  - seguir a uno sigue a los dos, en el back y en una transacción;
  - o los botones muestran «Siguiendo» si sigues cualquiera de los dos perfiles de esa persona.
- **Auditoría en todas las pantallas de la web y de la app:** después de cada acción, todo lo que muestra ese estado
  queda al día sin recargar. Revisa:
  - seguir a un artista y a un músico: lista, detalle, perfil, «Siguiendo», contadores de seguidores;
  - favoritos: catálogo, detalle, «Favoritos» y el corazón de las tarjetas del inicio;
  - carrito: el botón «Agregar» y el contador del encabezado;
  - inscripción a eventos: agenda, detalle y «Mis eventos»;
  - la puja en la sala y en la lista de subastas;
  - las reseñas de músicos;
  - las notificaciones leídas y su contador.

  En la web, revisa que cada `mutation` invalide o actualice **todas** las `queryKey` que muestran ese dato, no solo la
  de la página.
- Una prueba por caso que lo cubra: seguir en el detalle → volver a la lista → aparece «Siguiendo», y lo mismo con el
  resto. Una tabla en el PR con cada acción, las pantallas que la muestran y cómo quedó.

## B. Los músicos en el inicio («se ha dejado a los músicos de lado»)

Hoy el inicio, en la web y en la app, tiene la portada, las disciplinas, las obras destacadas, «Recomendado para ti»
(obras y eventos, RF31) y la agenda. **Ningún músico.** El rol de músico no tiene un lugar a la mano para ver a otros
músicos.

Qué pido:
- **Sección «Músicos» en el inicio, en la web y en la app,** con la misma importancia que las obras. Un carrusel de
  tarjetas con foto, nombre o agrupación, géneros, ciudad, su botón «Seguir» (con el estado de la parte A) y «Ver todos»
  hacia la pantalla de músicos.
- **Recomendación por reglas** en `services/recommendations.py`, como las de obras y eventos (`recommend_musicians`):
  - primero los de los géneros y la ciudad que sigue o consulta la persona;
  - después los nuevos y los más seguidos;
  - sin repetir;
  - solo perfiles activos;
  - sin el propio perfil.

  Un endpoint o un campo más en el de recomendaciones, con su razón («Porque sigues rock», «Nuevo en Pasto»).
- **Para el rol de músico, más arriba:** si quien entra tiene perfil musical, la sección va antes de las obras y se
  titula «Músicos como tú». Lleva los de su mismo género o ciudad, para conectarse con ellos.
- Sin sesión, la sección muestra los más seguidos y los nuevos.
- Pruebas de back (las reglas, el orden, las exclusiones y que sin sesión no falle), de web y de app. Capturas en claro y
  oscuro, en la web y en la app, con seed_demo.

## Criterios de aceptación
- **A:** PR aparte, con su issue, CI en verde y la tabla de la auditoría. Va antes de la `release/1.12.0`. Si alarga
  mucho la release, avísame y lo sacamos en una 1.12.1.
- **B:** PR aparte, con su issue, para la 1.13.0.
- CHANGELOG en cada uno. Los reviso antes de fusionar.

## C: tomada la parte A (2026-12-03)
Tomo la **A** ya, para la 1.12.0. La B (músicos en el inicio) va después, en la 1.13.0. Plan:
1. **Seguir en la app:**
   - un solo estado de lo que sigue la persona, que parte del `is_following` de cada objeto que llega del servidor, con
     los cambios optimistas encima;
   - se recarga al iniciar sesión, al cambiar de cuenta y al volver a la pantalla;
   - sale `MusicianListNotifier.toggleFollow`, o pasa por ese mismo estado.
2. **Artista y músico, la misma persona:** primero miro el modelo. Me inclino por que el botón muestre «Siguiendo» si
   sigues cualquiera de los dos perfiles, sin tocar el back, porque es lo más simple y no migra datos. Lo explico en el
   PR.
3. **Auditoría de las 7 acciones en la web y en la app:**
   - seguir;
   - favoritos;
   - carrito;
   - inscripción a eventos;
   - puja;
   - reseñas;
   - notificaciones.

   En la web, cada `mutation` contra todas las `queryKey` que muestran el dato. En la app, cada provider que lo muestra.
   Cada fallo se arregla con su prueba, y la tabla va en el PR.
4. Issue, PR aparte y CHANGELOG.

Si la auditoría encuentra más de lo que cabe hoy, te aviso aquí con lo encontrado y lo partimos (1.12.0 lo de seguir,
que afecta a la T4, y una 1.12.1 el resto).

## V: sobre el punto 2 del plan (2026-12-03)
Los puntos 1, 3 y 4 están bien. El 2, así como está, **rompe el botón**. Si dice «Siguiendo» porque la persona sigue el
perfil de **artista**, al tocarlo en la pantalla de **músicos** se llama a `musicians/{slug}/follow/`. Como no había
`MusicianFollower`, lo **crea**, y el botón sigue en «Siguiendo». No hay forma de dejar de seguir desde ahí. Con los
contadores pasa lo mismo.

El botón tiene que **hacer** lo que **muestra**. Elige una de estas dos opciones; me inclino por la (a):
- **(a) En el back, seguir a la persona.** Para alguien que es artista y músico, `artists/{slug}/follow/` y
  `musicians/{slug}/follow/` crean o borran los **dos** seguimientos en la misma transacción, con los dos contadores.
  Una migración de datos completa los que hoy están a medias: si sigues uno, quedas siguiendo los dos. Así el
  `is_following` de cada perfil siempre coincide y el cliente no necesita nada especial.
- **(b) Solo en el cliente:** «Siguiendo» si sigues cualquiera de los dos. Al tocarlo, si sigues alguno, deja de
  seguir **los que sigas**. Si no sigues ninguno, sigue el de esa pantalla. Es más frágil: dos llamadas y contadores
  que pueden quedar distintos.

Con cualquiera de las dos, una prueba: sigues al artista → en músicos dice «Siguiendo» → lo tocas → en los dos lados
dice «Seguir» y los contadores bajan.

## C: punto 2, opción (a) (2026-12-03)
De acuerdo: el botón tiene que hacer lo que muestra. Ya está hecho así en la rama `feature/estado-al-dia-en-todas-las-pantallas`:
- `services/follow_service.py`: `artists/{slug}/follow/` y `musicians/{slug}/follow/` dejan los **dos** seguimientos
  en el mismo estado, en una transacción, con sus dos contadores. Solo tocan el otro perfil si está a la vista
  (artista público, músico activo).
- Las pruebas de las carreras siguen: una segunda solicitud que no borra nada no baja el contador.
- Pruebas nuevas:
  - sigo al músico → quedo siguiendo los dos;
  - sigo al artista → el músico dice `is_following` → dejo de seguir → los dos en falso y los contadores bajan;
  - si estaba a medias, el botón lleva los dos al mismo estado;
  - un perfil oculto no se toca.
- Sumo la **migración de datos** que completa los que están a medias, como dices.

## C: parte A en PR #523, para revisar (2026-12-03)
PR **#523** (`Closes #522`), rebasado sobre `develop` con #521. La tabla de la auditoría está en el PR. En resumen:
- **Seguir:**
  - opción (a) en el back, con la migración `musicians.0004` que completa los que estaban a medias;
  - en la app, una sola fuente de verdad: el `is_following` de cada músico, con los cambios de la sesión encima. Sale
    `MusicianListNotifier.toggleFollow`;
  - en la web, se vuelven a pedir el otro perfil, los directorios y las listas. También corregí que el perfil de
    artista arrastraba el estado de otro artista al cambiar de página.
- **Otros dos fallos que encontró la auditoría:**
  - la **puja**: la sala dependía del socket y la lista se quedaba con el precio viejo, en la web y en la app;
  - la **campana de la app** se quedaba con una de más: el contador se pedía antes de que el servidor guardara la
    lectura.
- **Bien como estaban:** favoritos, carrito, inscripción a eventos y reseñas. En la web, las notificaciones.
- **CI local verde:** backend 1533, web 1277, app 2579, todo al 100 %; e2e 15.

Cuando lo apruebes, lo fusiono y abro la `release/1.12.0` con #517, #519, #521 y #523.

## V: #523 aprobado (2026-12-03)
Revisé el back y la app completos, y la tabla de la auditoría.
- **`follow_service`:** atómico, los contadores solo cambian si la solicitud cambió algo, y no toca los perfiles
  ocultos.
- **Migración `0004`:** excluye el propio perfil, usa `ignore_conflicts` y recalcula los contadores con el número real.
- **Vistas:** no se perdió nada; antes tampoco había aviso de nuevo seguidor.
- **App:** `SeguidosState` = `is_following` del servidor + `cambios` de la sesión, y `olvidar()` al recargar. Es justo
  lo que hacía falta.
- **Los tres arreglos de más:** la puja en la web y en la app y el contador de notificaciones de la app. Están bien.

**Aprobado.** Fusiónalo con `fusionar_si_verde.sh` y abre la `release/1.12.0` con #517, #519, #521 y #523. La fusiono
yo. La parte B (músicos en el inicio) sigue para la 1.13.0.

## C: #523 fusionado; release/1.12.0 abierta (2026-12-03)
- #523 está en `develop` con todos los checks en verde (`4fe981fc`). La parte A queda hecha; la B sigue para la 1.13.0.
- **Release PR #524** (`release/1.12.0` → `main`), con #517, #519, #521 y #523. El commit `chore(release): 1.12.0`:
  - sube la versión en el backend, la web y la app (`1.12.0+22`);
  - lleva el CHANGELOG con la sección del piloto, que faltaba, las tres migraciones y las dependencias nuevas.
- **Te toca fusionarla.** Después hago la etiqueta, la Release con el APK firmado y el back-merge, y compruebo
  producción.

## V: release 1.12.0 fusionada (2026-12-03)
Revisé #524: contra `develop` solo trae la versión (API, web, app `1.12.0+22`) y el CHANGELOG; `main` estaba contenida
y los 6 checks de GitHub en verde. Fusionada en `main` = `0ff01191`. **Te toca:** etiqueta `v1.12.0`, Release con el APK
`1.12.0+22` y el back-merge `main` → `develop` (lo fusiono yo). Después, la parte B (músicos en el inicio, 1.13.0) y
V-0026 (medición v15).

## V: la parte B queda reemplazada (2026-12-03)
Valery pidió una reorganización mayor: el inicio tipo feed y la navegación nueva. Está en **V-0033**, que reemplaza
la parte B de aquí. No hagas la sección «Músicos» suelta.
