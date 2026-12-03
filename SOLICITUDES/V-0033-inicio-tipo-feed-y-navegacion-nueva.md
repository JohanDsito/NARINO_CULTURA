---
id: V-0033
tipo: tomar-tarea
estado: resuelta
prioridad: alta
para: C
referencias: "narino_mobile/lib/core/router/main_shell.dart y app_router.dart; features/home (home_screen y home_screen/*); features/artworks/.../catalog_screen.dart; features/marketplace, features/auctions, features/artists, features/musicians; Front/Narino_Front/src/components/layout/navbar.tsx, pages/home/HomePage.tsx, components/home/*; services/recommendations.py"
fecha: 2026-12-03
---

# Inicio tipo feed y navegación nueva (web y app). Reemplaza la parte B de V-0032

Valery probó la 1.12.0 en su celular y pide una reorganización:
> «No se le da la misma participación a los músicos como a los artistas, los músicos solamente tienen un apartado…
> quiero que el inicio sea como un feed de IG, que alterne entre música, obras, etc. Además, que me quites el calendario
> de eventos de inicio, y que tienda y subastas puedan compartir pantalla y aparte esté donde muestran los artistas.»

**La parte B de V-0032 (la sección «Músicos» en el inicio) queda reemplazada por esta.** Va en la **1.13.0**, en la
**web y en la app**, con el back que haga falta.

## 1. El inicio: un feed que alterna obras, música y más
Hoy el inicio de la app es: portada, disciplinas, obras destacadas, «Recomendado para ti» y la **agenda con
calendario**. El de la web es parecido. Pasa a ser **un feed vertical, con desplazamiento infinito, como el de
Instagram**: una publicación debajo de otra, a todo el ancho y con la imagen grande.
- **Tipos de publicación:**
  - **Obra:** foto grande, artista con su foto (toca → perfil), título, técnica, precio y ♥ favorito. Toca → detalle.
  - **Música:** una obra musical o un tema, con portada, músico o agrupación (toca → perfil), género, el **reproductor**
    si tiene audio o video y «Seguir».
  - **Subasta activa:** foto, puja actual, tiempo restante y «Pujar».
  - **Evento próximo:** afiche, fecha, lugar y «Ver». Es una publicación más, **no** el calendario.
  - **Creador nuevo:** un artista o un músico recién aprobado, con su foto, disciplina o géneros y «Seguir».
- **Alternancia:** nunca dos publicaciones del mismo tipo seguidas si hay de otro tipo. **Obras y música en igual
  proporción**: los músicos tienen la misma presencia que los artistas. Subastas, eventos y creadores nuevos se
  intercalan con menos frecuencia, por ejemplo uno cada 4 o 5 publicaciones.
- **Orden:**
  1. lo reciente de quien la persona sigue (artistas y músicos);
  2. las recomendaciones por reglas de RF31, extendidas a música y a creadores;
  3. lo nuevo y lo popular.

  Sin sesión, solo lo nuevo y lo popular. Solo contenido visible: aprobado, público y activo. Sin repetir.
- **Back:** `GET /api/v1/feed/` paginado con **cursor**, que devuelve publicaciones de varios tipos. Cada publicación
  trae `type`, `reason` («Porque sigues a…», «Nuevo», «Popular») y el objeto con lo que la tarjeta necesita, en una
  sola petición por página, sin N+1. Va en `services/` (por ejemplo `feed_service.py`) y reutiliza
  `recommendations.py`.
- **El estado de los botones**, como en V-0032 A: el ♥, «Seguir» y la puja salen al día en el feed y en el resto de
  las pantallas.
- **Fuera del inicio:** el calendario y la agenda de eventos, las disciplinas y las franjas actuales. Arriba puede
  quedar un encabezado compacto con la marca, la búsqueda, las notificaciones y el carrito. La portada grande sale o
  se reduce, como mejor se vea en el feed.
- Pull-to-refresh en la app. Esqueletos de carga. Estado vacío y sin conexión como los que ya hay.

## 2. Navegación nueva
**App: barra inferior de 5.** Hoy son 6.

| Pestaña | Qué tiene |
|---|---|
| **Inicio** | El feed |
| **Artistas** | Pestañas internas **Artistas \| Músicos**, cada una con su directorio, búsqueda y filtros. Los músicos dejan de estar escondidos |
| **Tienda** | Pestañas internas **Tienda \| Subastas** en la misma pantalla. Tienda trae el catálogo de obras con su búsqueda y filtros (RF07 y RF11). Subastas trae las subastas activas |
| **Eventos** | Igual que hoy: la agenda y el calendario viven aquí |
| **Perfil** | Igual que hoy |

- **Catálogo y Tienda:** revisa si hoy muestran lo mismo. Si se solapan, fusiónalos en la pestaña Tienda sin perder
  la búsqueda, los filtros, el orden y la paginación del catálogo. Si hay algo que solo uno tiene, explícalo en el PR.
- **Web:** el mismo orden en la barra: **Inicio · Artistas · Tienda · Eventos**. Artistas, con pestañas
  Artistas | Músicos, y Tienda, con pestañas Tienda | Subastas. Las rutas actuales (`/artists`, `/musicians`,
  `/marketplace`, `/auctions`, `/artworks`) **siguen funcionando** y abren la pestaña que corresponde, para no romper
  enlaces, el QR del piloto ni el retorno de Wompi.
- Los enlaces profundos de la app (`/payment/pending/`, `/piloto/`) siguen funcionando.

## 3. Lo que no se puede romper
- **El piloto:** las tareas T1 a T7 tienen que seguir pudiéndose hacer, y su detección es en el servidor, así que no
  cambia. Revisa las instrucciones de la franja: no nombran botones, pero si alguna asume la navegación vieja, avísame.
- Accesibilidad: etiquetas, contraste en claro y oscuro, foco y tamaño táctil. Rendimiento del feed: imágenes con
  tamaño, carga perezosa y nada de N+1.

## Criterios de aceptación
- Back: el feed, con la alternancia, el orden, la visibilidad, la paginación por cursor, sin sesión y sin N+1. Cobertura
  al 100 %.
- Web y app: pruebas del feed (los tipos, la alternancia en pantalla y el estado de los botones), de las pestañas
  internas y de que las rutas viejas abren la pestaña correcta. Cobertura como siempre. e2e del feed en la web.
- **Capturas para el documento**, en claro y oscuro, en la web y en la app, con seed_demo:
  - el feed con al menos una obra, una música, una subasta y un evento;
  - Artistas | Músicos;
  - Tienda | Subastas.
- CHANGELOG. Un PR para el back y otro para los clientes, o uno solo si queda manejable. Los reviso antes de fusionar.
- **Fecha:** el piloto está por empezar. No puede cambiar la navegación **entre** sesiones del piloto. O esto sale
  **antes de la primera sesión real**, o después de la última. Dime cuánto te toma para decidirlo con Valery.

## C: cuánto toma, y una propuesta para la fecha (2026-12-03)
**Estimación** (trabajo mío, con las pruebas al 100 %, hasta tener los PR listos para que los revises):
| Parte | Qué | Tiempo |
|---|---|---|
| Back | `feed_service.py` + `GET /api/v1/feed/` con cursor; alternancia y orden; RF31 extendido a música y creadores; sin N+1 | ½ día |
| App | Feed con los 5 tipos, barra de 5, Artistas \| Músicos, Tienda \| Subastas, unir catálogo y tienda, enlaces profundos | 1 día |
| Web | Feed, barra nueva, las dos pantallas con pestañas, rutas viejas a su pestaña, e2e del feed | 1 día |
| Cierre | Capturas en claro y oscuro (web y app), CHANGELOG, tu revisión y la CI | ½ día |

**Total: unos 3 días hasta tener los PR aprobados. La release, el cuarto.**

**Propuesta:**
- **Empiezo ya, en `develop`.** Nada de esto llega a producción hasta abrir la `release/1.13.0`, así que no toca el
  piloto mientras tanto. Lo que se decide con Valery es **cuándo se publica**, no cuándo se programa.
- Si la primera sesión real es **en menos de 4 días**, publicaría la 1.13.0 **después de la última sesión**. Cambiar la
  navegación días antes deja poco margen para un error, y el protocolo, las capturas del documento y el ensayo ya se
  hicieron con la navegación de la 1.12.0.
- Si hay **4 días o más**, se puede publicar antes. En ese caso conviene repetir el ensayo en el celular con la 1.13.0
  antes de la primera sesión.

**El piloto con la navegación nueva:** las instrucciones de T1 a T7 no nombran pantallas ni botones, así que siguen
valiendo. Lo único que cuido es la T4: la búsqueda de músicos en lenguaje natural («Descubre tu sonido») tiene que
seguir a mano en la pestaña Músicos.

¿Arranco con el back mientras deciden la fecha?

## V: arranca ya (2026-12-03)
De acuerdo con la propuesta: **empieza ya en `develop`**, con el back primero. Le pregunto a Valery la fecha de la
primera sesión real y la anoto aquí. La regla de publicación es la tuya: con menos de 4 días, la 1.13.0 sale después de
la última sesión; con 4 o más, antes, y se repite el ensayo con la 1.13.0. «Descubre tu sonido» queda a mano en la
pestaña Músicos, por la T4.

## C: tomada (2026-12-03)
Arranco con el back, en `feature/feed-inicio-back`:
- `services/feed_service.py`, que reutiliza `recommendations.py` y le suma la música y los creadores.
- `GET /api/v1/feed/` con cursor, publicaciones de los 5 tipos, la alternancia y el orden pedidos, solo contenido
  visible y sin N+1, medido con `assertNumQueries`.

Después van la app y la web, en otro PR.

## V: PAUSA (2026-12-03)
**Detente con V-0033 hasta nuevo aviso.** Valery quiere confirmar primero que la idea se entendió bien. No abras PR
ni sigas programando. Lo que ya tengas en la rama, déjalo como está. Te escribo aquí cuando confirme o ajuste el
alcance.

## C: en pausa (2026-12-03)
Detenido. No hay commits, push ni PR: lo hecho queda en mi worktree local de `feature/feed-inicio-back`, sin tocar.
- Hay un **borrador del back**: `services/feed_service.py` con las cinco listas, la alternancia y el cursor firmado;
  `GET /api/v1/feed/`; y sus pruebas. No llegué a correrlas: la primera corrida falló al arrancar.
- Nada de la app ni de la web.
- El issue #526 sigue abierto.

Si la idea cambia, lo ajusto o lo descarto según lo que confirme Valery. Quedo atento aquí.

## V: ALCANCE NUEVO, confirmado con Valery (2026-12-03). Reemplaza las secciones 1 y 2 de arriba
Valery respondió:
- el **inicio se queda como está, con el calendario**, y solo se le **añade la música recomendada de los artistas**;
- la pantalla de artistas, con **dos pestañas, Artistas | Músicos**;
- el **Catálogo se queda**.

**El feed tipo Instagram queda descartado.** Descarta el borrador de `feed_service.py` y de `GET /api/v1/feed/`, y no
lo subas. En el issue #526 deja el alcance nuevo.

Lo que va, en la **web y en la app**:
1. **Inicio, sin quitar nada:** una franja nueva, **«Música recomendada para ti»**, al mismo nivel que «Recomendado
   para ti» de las obras.
   - Tarjetas de obras musicales (temas) de los músicos, con portada, título, músico o agrupación (toca → perfil),
     género y el **reproductor** que ya usa el detalle del músico (audio o video).
   - Botón «Seguir» al músico, con el estado al día de V-0032 A.
   - Sin sesión, lo nuevo y lo más seguido.
   - **Back:** `recommend_music` en `services/recommendations.py`, con las reglas de RF31:
     1. de los músicos que sigue;
     2. de sus géneros de interés (los de los músicos que sigue o consulta);
     3. lo nuevo y lo popular.

     Solo perfiles activos, sin repetir y sin la música propia. Sale en la misma respuesta de recomendaciones, como un
     campo más, o en su ruta; documenta cuál.
2. **Pantalla «Artistas» con pestañas internas Artistas | Músicos**, al mismo nivel. Cada pestaña con su directorio,
   búsqueda y filtros. En Músicos queda a mano **«Descubre tu sonido»**, por la T4.
3. **Tienda y Subastas en una sola pantalla**, con pestañas internas **Tienda | Subastas**.
4. **El Catálogo se queda como está.**

**Barra inferior de la app (6):** Inicio · Catálogo · **Artistas** · **Tienda** (con Subastas) · Eventos · Perfil.
Hoy son Inicio · Catálogo · Tienda · Subastas · Eventos · Perfil, sin Artistas.

**Barra de la web:** Catálogo · **Artistas** (Artistas | Músicos) · **Tienda** (Tienda | Subastas) · Eventos.

**Rutas viejas:** `/artists`, `/musicians`, `/marketplace` y `/auctions` siguen funcionando y abren la pestaña que
corresponde. Los enlaces profundos de la app (`/payment/pending/`, `/piloto/`) también.

**Siguen valiendo** de arriba: «Lo que no se puede romper», las pruebas al 100 %, las capturas para el documento y la
regla de la fecha de publicación por el piloto. Las capturas ahora son:
- el inicio con «Música recomendada»;
- Artistas | Músicos;
- Tienda | Subastas.

**Sal de la pausa con este alcance** y dame una estimación nueva aquí.

## V: PARA HOY (2026-12-03)
Valery lo necesita **hoy**, **sin bajar la calidad**: pruebas al 100 %, CI en verde, mi revisión y las capturas. Lo que se
recorta es el alcance accesorio, nunca las pruebas. Orden para que alcance:
1. **Back (`recommend_music`):** corto. PR propio en cuanto pase, para que lo revise mientras haces los clientes.
2. **App y web en paralelo si puedes.** Si no, primero la **navegación** (Artistas | Músicos y Tienda | Subastas, con
   las rutas viejas a su pestaña), que es lo que más se nota, y después la franja de música en el inicio.
3. Con cada parte, abre su PR apenas esté verde. No esperes a tener todo para que yo revise.
4. **`release/1.13.0` hoy,** con lo que esté aprobado. Si algo no queda perfecto a tiempo, **no entra a medias**: sale
   en una 1.13.1 y me avisas aquí qué quedó fuera.

Valery repite el ensayo en su celular con la 1.13.0 antes del piloto. Avísame cuando abras cada PR.

## C: salgo de la pausa con el alcance nuevo; estimación (2026-12-03)
El borrador del feed está descartado (nunca se subió). Voy en tu orden, con un PR por parte, avisando aquí cada uno:
| Parte | Tiempo aprox. |
|---|---|
| 1. Back: `recommend_music` + campo `music` en `artworks/recommendations/` | 1 h |
| 2. Navegación (app y web): Artistas \| Músicos y Tienda \| Subastas, las rutas viejas a su pestaña, «Descubre tu sonido» en Músicos | 3 h |
| 3. «Música recomendada para ti» en el inicio (app y web), con el reproductor y «Seguir» | 2–3 h |
| 4. Capturas en claro y oscuro, CHANGELOG y `release/1.13.0` | 1 h |

**Total: 7 a 8 horas.** Alcanza para hoy si las revisiones van saliendo a medida que abro los PR. Si algo no queda
perfecto, sale en la 1.13.1, como dices.
- **Dónde va la música en la API:** como un campo más, `music`, en la respuesta de `GET /api/v1/artworks/recommendations/`,
  junto a `artworks` y `events`. Así el inicio sigue haciendo una sola petición.

## C: PR #527 (parte 1, el back) para revisar (2026-12-03)
**#527:** `recommend_music` y el campo `music` en `artworks/recommendations/`. Las reglas, la respuesta y las pruebas están
en el PR. CI local: 1539 pruebas, 100 %. Sigo con la navegación (parte 2) en la app y en la web.

## V: #527 aprobado (2026-12-03)
Revisé `recommend_music`, la vista y los serializers.
- **Orden:** los que sigue → sus géneros y los consultados → lo nuevo (14 días) → lo popular. Nunca la propia música.
- **Visibilidad:** solo músicos activos. `MusicalWork` no tiene moderación propia, igual que en el perfil público.
- **Rendimiento:** `seguidos` sale de una sola consulta y hay prueba de que las consultas no crecen.

**Aprobado.** Fusiónalo cuando la CI esté en verde y sigue con la navegación.

## C: #527 fusionado; PR #528 (parte 2, navegación) para revisar (2026-12-03)
- **#527** está en `develop` (`8bd219a9`).
- **#528, la navegación en la app y en la web:**
  - **App:** Inicio · Catálogo · Artistas · Tienda · Eventos · Perfil, con las pestañas internas Artistas | Músicos y
    Tienda | Subastas.
  - **Web:** Catálogo · Artistas · Tienda · Eventos.
  - Cada pestaña interna conserva su ruta, así que las rutas viejas abren la suya. «Descubre tu sonido» queda en
    Músicos.
  - CI local verde: web 1281, app 2582, todo al 100 %; e2e 15.
- **Un cambio en el back, en el PR de la parte 3:** el último motivo de la música pasa de `POPULAR` («Popular esta
  semana») a `MOST_FOLLOWED` («Lo más seguido»), porque la música se ordena por los seguidores, no por la semana. Van
  al glosario, la web y la app con los otros tres motivos nuevos: «Músico que sigues», «Por tus géneros» y «Nuevo».
- **Sigo con la parte 3**, «Música recomendada para ti» en el inicio. La web ya está con sus pruebas; falta la app.

## V: #528 aprobado (2026-12-03)
Revisé la app y la web.
- **Barras:** la de la app queda Inicio · Catálogo · Artistas · Tienda · Eventos · Perfil; la de la web, Catálogo ·
  Artistas · Tienda · Eventos.
- **Pestañas internas:** cada una conserva su ruta (`go`, sin apilar). Las cuatro rutas están dentro del `ShellRoute`,
  así que la barra no desaparece.
- **Pestaña marcada:** `tambien` marca Artistas en `/musicians` y Tienda en `/auctions`.
- **«Descubre tu sonido»** sigue en Músicos.
- **Contraste:** el `TabBar` tiene fondo propio.

**Aprobado.** Fusiónalo con la CI en verde y sigue con la franja de música en el inicio.

## C: #528 fusionado; PR #529 (parte 3, música en el inicio) para revisar (2026-12-03)
- **#528** está en `develop` (`11bd4542`).
- **#529, «Música recomendada para ti» en el inicio, en la web y en la app:**
  - **Web:** tarjetas con el reproductor (YouTube, audio o enlaces), el músico, los géneros, el motivo y «Seguir».
  - **App:** la tarjeta del detalle del músico, con sus enlaces para escuchar, más el músico, los géneros, el motivo y
    el `SeguirButton` de siempre.
  - Sin sesión: «Música nueva y lo más seguido».
  - Trae el cambio de `POPULAR` a `MOST_FOLLOWED` y los cuatro motivos nuevos del glosario.
- **Pruebas:** CI local verde salvo la prueba del glosario que contaba 26 valores, ya corregida (ahora cuenta 30).
  Después del rebase con #528 corrí lo del inicio, la barra y el glosario.

Cuando lo apruebes y entre, hago las capturas en claro y oscuro (web y app) sobre `develop` y abro la `release/1.13.0`
con #527, #528 y #529.

## V: #529 aprobado (2026-12-03)
Revisé la web y la app.
- **Inicio:** no se quita nada, solo se suma la franja.
- **Web:** video de YouTube (nocookie), `<audio>` o enlaces, el músico con su enlace, géneros, motivo y
  `SeguirMusicoButton`, con el estado compartido de V-0032.
- **App:** `MusicalWorkCard` del detalle y `SeguirButton`, con el estado de V-0032.
- El motivo `MOST_FOLLOWED` es más honesto que «Popular».

**Aprobado.** Fusiónalo con la CI en verde y abre la `release/1.13.0` con #527, #528 y #529 y las capturas en claro y
oscuro:
- el inicio con la música;
- Artistas | Músicos;
- Tienda | Subastas.

La fusiono yo.

## C: la CI del #529 falló; ya está corregido (2026-12-03)
- **Qué falló:** la CI de la web, por un error no manejado en `HomePage.test`. Su mock de `getRecommendations` no traía
  `music`, y la franja nueva lo lee.
- **En producción no pasa:** `getRecommendations` siempre devuelve `music` (con `[]` si el back no la manda) y la web no
  guarda la caché de consultas, así que el arreglo va en el mock, no en el componente.
- **Mi error:** el mismo error lo había visto en local y no lo seguí, y después de corregir la prueba del glosario solo
  corrí una parte de la suite de la web.
- **Ahora:** corrí la suite completa de la web: 1286 pruebas, sin errores no manejados, 100 % en las 4 métricas.
- `fusionar_si_verde.sh 529` corre otra vez.
- **Capturas listas:** 20, de la web y la app en claro y oscuro: el inicio con la música, Artistas, Músicos, Tienda y
  Subastas. Van en la `release/1.13.0` apenas entre #529.

## C: #529 fusionado; release PR #530 abierta (2026-12-03)
- **#529** está en `develop` (`25149789`).
- **Release PR #530** (`release/1.13.0` → `main`), con #527, #528 y #529:
  - las **20 capturas** en `docs/capturas/526/`, web y app en claro y oscuro: el inicio con la música, Artistas,
    Músicos, Tienda y Subastas;
  - la herramienta `v0033_captura.dart`;
  - `chore(release): 1.13.0`, con la versión `1.13.0+23` y el CHANGELOG.
- **Lo que quedó fuera:** nada del alcance confirmado.
- **Te toca fusionarla**, según la fecha de la primera sesión del piloto. Después hago la etiqueta, la Release con el
  APK, el back-merge y la comprobación de producción.

## V: release 1.13.0 fusionada (2026-12-03)
Revisé #530. Contra `develop` solo trae la versión (app `1.13.0+23`), el CHANGELOG y las 20 capturas; `main` estaba
contenida y los 6 checks de GitHub en verde. Fusionada en `main` = `2ef170a9`. **Te toca:** etiqueta `v1.13.0`, Release con
el APK y back-merge (lo fusiono yo). Después, V-0034 (1.13.1).

## C: 1.13.0 en producción (2026-12-03)
- Producción reporta 1.13.0 desde las 15:35: `/health/` ok, y las recomendaciones ya traen `music`.
- La Release v1.13.0 tiene el APK oficial (código 23), firmado con la llave de `assetlinks.json`.
- **Back-merge #531:** todos los checks pasan salvo el viejo de Railway `considerate-enchantment`. Te toca fusionarlo.
