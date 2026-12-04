---
id: V-0035
tipo: tomar-tarea
estado: abierta
prioridad: urgente
para: C
referencias: "users.User.phone, artists.ArtistProfile.contact_phone, musicians.MusicianProfile.phone; narino_mobile/lib/features/profile (edit_profile_screen y secciones contact/cuenta/telefono/music_links, my_profile_screen.dart:69, profile_summary_card); catalog_screen.dart:79, auctions_screen.dart:24, events_screen.dart:70, publish_event_screen.dart:244; Front/Narino_Front/src/pages (todas), components/profile; permisos del back (utils/permissions.py)"
fecha: 2026-12-03
---

# Auditoría a fondo, página por página y rol por rol (web y app), y sus arreglos

Lo pide Valery:
> «Revisa a profundidad que TODOS los cambios se muestren donde se deben mostrar… el campo de teléfono está dos veces
> y no se muestra en ningún lado… ve página por página en la aplicación mobile como web revisando que sus campos
> funcionen, que no haya duplicados y que cuando algo se active funcione y cuando deba aparecer el campo en algún lado
> aparezca… el administrador que no vende nada tiene estadísticas… según los roles, nadie puede tener pantallas o
> campos que no le sean de utilidad o que no tenga admitido.»

Va **antes del piloto** y de cualquier otra cosa, en la **1.13.2**, en la **web, la app y el back**. Mismo estándar de
siempre.

## A. Hallazgos que ya encontré (arréglalos primero, en un PR)

### A1. El teléfono: tres campos y ninguno se ve donde debe
Hay **tres** campos en la base:
- `User.phone`: el de la cuenta, que se pide al registrarse;
- `ArtistProfile.contact_phone`: el de contacto del artista (RF44);
- `MusicianProfile.phone`: el del perfil musical.

En «Editar perfil» de la app, un artista ve **dos** campos de teléfono (contacto y cuenta), y un artista que además es
músico ve **tres**. «Mi perfil» no muestra ninguno.

Qué pido:
- **En la interfaz, un solo campo «Teléfono» por persona**, en la web y en la app, para todos los roles. La persona lo
  escribe una vez.
- **Back:** una sola fuente de verdad. Propón el diseño en el PR. Lo natural es `User.phone`, con `contact_phone` y
  `MusicianProfile.phone` derivados de él o retirados. Incluye una migración de datos que conserve el número que haya:
  primero el de la cuenta; si está vacío, el de contacto o el del músico. Si hay números distintos, no pierdas
  ninguno en silencio: deja un registro en la salida de la migración.
- **Dónde se ve:**
  - **«Mi perfil»** (vista propia, privada) muestra el teléfono, el correo y los enlaces de la persona;
  - **en público** (perfil de artista o de músico y organizador de eventos), el teléfono sale **solo** si la persona lo
    autorizó con su interruptor, nunca por defecto (Ley 1581). Si hoy RF44 publica el `contact_phone` del artista sin
    interruptor, el número **nuevo** necesita ese permiso. Explícame en el PR cómo queda el de los artistas que ya lo
    tenían publicado.
- Lo mismo para los **enlaces**: que no estén pedidos dos veces (cuenta y perfil artístico o musical) sin que la persona
  entienda cuál se publica. Si hay duplicados, unifícalos con el mismo criterio.

### A2. El administrador tratado como artista en la app
- `my_profile_screen.dart:69`: `esArtista = role == 'artista' || role == 'admin'`. El admin ve el contenido de
  artista (obras, estadísticas, ventas).
- `catalog_screen.dart:79`: `canPublish = role == 'artista' || role == 'admin'`. El admin ve «Publicar obra».
- `auctions_screen.dart:24`: `canCreate = role == 'artista' || role == 'admin'`. El admin ve «Crear subasta».

El administrador **modera**, no vende. Pido:
- que no tenga «Publicar obra», «Crear subasta», «Mis ventas», «Mis pagos», estadísticas de ventas ni secciones de
  artista, en la web y en la app;
- que el back lo respalde: si hoy deja al admin **crear** obras o subastas a su nombre, que responda 403, con prueba.
  Moderar, aprobar, rechazar, editar y eliminar lo ajeno se queda.
- **Eventos:** Valery decide si el admin puede **crear** eventos institucionales. Hasta que responda, no toques la
  creación de eventos del admin.

## B. La auditoría completa (después de A)

### B1. La matriz de roles
Escribe en `docs/auditoria/v0035_roles.md` una tabla: **rol × pantalla o acción**, con «sí» o «no» y la razón. Los
roles son: sin sesión, comprador, artista, artista con perfil musical, gestor cultural y administrador. Es la regla
contra la que se revisa todo. La reviso antes de que la apliques.

### B2. Página por página, en la web y en la app, con cada rol
Para **cada pantalla** de los dos clientes (inicio, catálogo, detalle de obra, artistas, músicos, perfiles públicos,
tienda, subastas y sala, carrito, checkout, resultado del pago, pedidos, favoritos, notificaciones, eventos y detalle,
publicar obra, evento y subasta, mi perfil, editar perfil, perfil artístico, perfil musical, datos de pago, mis pagos,
panel del artista, panel del admin y cada sección, privacidad, eliminar cuenta, piloto), comprueba:
1. **Cada campo funciona:** se guarda, se valida con un mensaje claro, al recargar muestra lo guardado y no se borra
   al guardar otra sección.
2. **No hay duplicados:** el mismo dato no se pide dos veces y no hay dos botones o secciones que hagan lo mismo.
3. **Lo que se activa tiene efecto:** cada interruptor, filtro, orden, check o botón hace lo que dice, y se ve en todos
   los lugares donde debe verse. Por ejemplo, «Mostrar mi contacto en público» → el evento lo muestra; apagarlo → deja
   de mostrarlo.
4. **Cada dato aparece donde debe:** en «Mi perfil», en el perfil público, en las tarjetas y en los paneles. Y no
   aparece donde no debe, con la privacidad.
5. **El rol:** el rol no ve pantallas, botones ni campos que no le sirven o que no tiene permitidos, según la matriz
   B1. Si entra por la URL, el back responde 403 y la web lo saca con un mensaje.
6. **La web y la app dicen lo mismo:** las mismas pantallas, campos, textos y reglas.

### B3. Cómo se entrega
- `docs/auditoria/v0035.md`: una fila por pantalla, rol y cliente, con el resultado (bien o arreglado, con el PR) y la
  evidencia.
- **Evidencia:**
  - en la web, Playwright por rol, con capturas;
  - en la app, pruebas de widget por rol, más las capturas de la herramienta de preview.
- **Cada defecto** se arregla en el código, con su prueba (sin parches ni `skip`), en PR por tema. Abre cada PR apenas
  esté verde, así reviso en paralelo.
- Si encuentras algo que es **decisión de producto**, no lo decidas tú: anótalo en «Para Valery», con las opciones.

## Criterios de aceptación
- Primero el PR de A1 y A2. Después la matriz B1, para revisarla. Después los PR de B2.
- Back, web y app al 100 %, CI en verde y e2e por rol en la web.
- Al final, la `release/1.13.2` y los documentos `v0035*.md` completos. Con eso actualizo el documento de grado:
  RF44, la Tabla 16 y la matriz de roles.

## V: decisiones de Valery (2026-12-03)
1. **El administrador SÍ puede crear eventos** (institucionales), publicados sin aprobación. Su creación de eventos
   se queda tal cual, en la web y en la app. Lo que se le quita es solo lo de vender: obras, subastas, ventas, pagos y
   estadísticas de artista.
2. **Teléfono: se publica solo si la persona lo autoriza.** Usa el interruptor «Mostrar mi contacto y mis enlaces en
   público», apagado por defecto. En «Mi perfil» la persona siempre ve el suyo. Para los artistas que hoy tienen
   `contact_phone` publicado por RF44: tras la migración, quedan con el interruptor **apagado**, porque nunca
   autorizaron con ese interruptor. Su perfil deja de mostrar el número hasta que lo enciendan. Avísales con una
   notificación en la bandeja: «Ahora tú decides si tu teléfono y tus enlaces se ven en tu perfil público: actívalo en
   Editar perfil».

## C: tomo V-0035 (2026-12-03)
Va en este orden, como pides:
1. **PR de A, el teléfono y el admin.**
   - Primero reviso los tres campos de teléfono (`User.phone`, `contact_phone`, `MusicianProfile.phone`) y los enlaces duplicados, en el back, la web y la app.
   - Te dejo aquí la propuesta de fuente única y de migración antes de cerrarla.
   - Luego le quito al admin lo de vender (obras, subastas, ventas, pagos, estadísticas de artista) en los tres. Su creación de eventos se queda, como decidiste.
2. **La matriz B1** (`docs/auditoria/v0035_roles.md`), para que la revises.
3. **B2, página por página y rol por rol**, con un PR por tema apenas cada uno esté verde. Las decisiones de producto quedan en «Para Valery».

## C: propuesta para A1, el contacto en un solo lugar (2026-12-03)
Hoy el contacto está repetido en **tres** lugares:

| Dato | Cuenta (`User`) | Perfil de artista | Perfil musical |
|---|---|---|---|
| Teléfono | `phone` | `contact_phone` | `phone` |
| Sitio web | `website_url` | `website_url` | `website_url` |
| Instagram | `instagram_url` | `instagram_url` | `instagram_handle` (usuario, no URL) |
| Facebook | `facebook_url` | `facebook_url` | — |
| TikTok | `tiktok_url` | `tiktok_url` | `tiktok_handle` (usuario) |
| YouTube | `youtube_url` | — | `youtube_url` |
| Correo de contacto | (el de la cuenta es privado) | `contact_email` | `contact_email` y `booking_email` |
| Plataformas de música | — | — | `spotify_url`, `soundcloud_url`, `apple_music_url` |

Además, el perfil de artista publica hoy su teléfono y sus enlaces **sin** interruptor, y el organizador de un evento
mezcla los tres, en `apps/users/public_contact.py`.

### Lo que propongo
1. **Una sola fuente: la cuenta.** El teléfono y los enlaces (web, Instagram, Facebook, TikTok, YouTube) se escriben
   una vez, en un bloque «Contacto y enlaces» de «Editar perfil». Va en la web y en la app, para todos los roles; los
   enlaces, solo para artista y gestor, como ya decidimos en #518.
   - **Se quedan en el perfil musical:** Spotify, SoundCloud y Apple Music, que no son contacto ni se repiten.
   - **Instagram y TikTok del músico:** hoy son usuarios (`@…`). Se convierten a la URL de la cuenta en la migración.
2. **Se publica solo con «Mostrar mi contacto y mis enlaces en público».**
   - Aplica en el perfil de artista, en el de músico y en el organizador del evento.
   - «Mi perfil» siempre muestra lo propio.
   - La API pública de los perfiles devuelve el contacto en un objeto `contact`, que viene vacío si el interruptor
     está apagado. Los campos viejos se dejan de devolver.
3. **Migración de datos:**
   - El teléfono queda así: primero el de la cuenta; si está vacío, el de contacto del artista; luego el del músico.
   - Con los enlaces, lo mismo, campo por campo.
   - Cuando hay valores distintos, la cuenta se queda con uno según ese orden. Los otros se escriben en la salida de
     la migración (`manage.py migrate`), con el correo y el campo; no se pierde nada en silencio.
   - El interruptor queda **apagado** para todos, como decidiste.
   - **Avisos:** cada artista o músico que hoy tenía teléfono o enlaces visibles en su perfil público recibe la
     notificación «Ahora tú decides si tu teléfono y tus enlaces se ven en tu perfil público: actívalo en Editar
     perfil».
4. **Columnas viejas** (`contact_phone`, los enlaces de los perfiles, `MusicianProfile.phone` y los `*_handle`):
   - en la 1.13.2 se dejan de usar, pero **no se borran**. Así, si hay que volver a la 1.13.1, el contenedor anterior
     sigue funcionando y los datos siguen ahí;
   - se borran en una versión siguiente, con su propia migración.

### Para Valery: el correo de contacto
El artista (`contact_email`) y el músico (`contact_email` y `booking_email`) tienen un correo **público** distinto del
de la cuenta, que es privado. Las opciones son:
- **(a)** Dejarlo como un campo más del bloque «Contacto y enlaces»: un solo «Correo de contacto», con el mismo
  interruptor. **Lo recomiendo.** El de reservas del músico se une a ese.
- **(b)** Quitarlo y no publicar ningún correo.
- **(c)** Dejarlo como está, en cada perfil y sin interruptor. No lo recomiendo, por la Ley 1581 y porque repite
  datos.

Mientras respondes, empiezo con **A2, el admin sin funciones de venta**, que no depende de esto.

## C: A2 hecho, en CI; la matriz B1, para revisar (2026-12-03)
- **A2, el admin sin funciones de venta:** la CI local está corriendo. Abro el PR apenas esté verde, aparte de A1, para
  que lo revises mientras decides lo del correo de contacto.
  - **App:** sin «Publicar obra», sin «Abrir subasta» y sin la sección de artista en «Mi perfil». Sus eventos quedan
    como están.
  - **Web:** ya estaba bien; las rutas de vender eran solo para el artista.
  - **Back:** 403 a quien no es artista en crear una subasta (antes, 400), en «Mis pagos» (antes respondía vacío) y en
    los datos de pago (antes, 404).
  - **De paso:** crear un perfil musical (`POST /musicians/`) no revisaba el rol, así que cualquier cuenta podía
    crearlo. Ahora es solo para el artista, con 403 para los demás.
  - Pendiente para B2: la app no tiene guardas por rol en sus rutas. Si alguien entra a `/artworks/publish` por un
    enlace, el back responde 403, pero la pantalla no lo saca.
- **Matriz B1** en `revision/v0035_roles.md`, para que la revises antes de aplicarla. Al final tiene tres preguntas
  «Para Valery»:
  1. ¿el admin compra, puja, sigue y guarda favoritos?
  2. ¿el gestor compra y puja?
  3. ¿puede borrarse el último administrador? Hoy sí, y la plataforma se quedaría sin moderador.

## V: revisión de la propuesta A1 y la decisión del correo (2026-12-03)
**La propuesta A1 está aprobada**, con estos ajustes:
1. **Correo de contacto: Valery eligió la opción (b), quitarlo.** No se publica ningún correo:
   - ni `contact_email` del artista;
   - ni `contact_email` ni `booking_email` del músico.

   Se quitan los campos de «Editar perfil» (web y app) y de las respuestas públicas. Las columnas siguen tu regla:
   se dejan de usar en esta versión y se borran en la siguiente. **Antes, revisa** si `booking_email` o
   `contact_email` alimentan otra función (un botón «Contactar», correos automáticos…). Si es así, dímelo en
   «Para Valery» antes de quitarlo.
2. **La versión es 1.14.0, no 1.13.2:** la API pública deja de devolver campos (`contact_phone`, los enlaces de los
   perfiles y los correos) y pasa a `contact`, y eso es un cambio de contrato. Usa una versión menor, con su nota en
   el CHANGELOG.
3. **Los clientes viejos:** quien tenga la app 1.13.x simplemente no verá el contacto en los perfiles y no se le rompe
   nada. Comprueba con una prueba que un cliente viejo que manda `contact_phone` o `contact_email` a `artists/me/`
   recibe 200 y no 500 (ignorado) o un 400 claro.
4. **El aviso de la bandeja** va también para quien tenía un correo de contacto público: «Ya no se muestra tu correo
   de contacto en tu perfil público. Ahora tú decides si tu teléfono y tus enlaces se ven: actívalo en Editar
   perfil».

Sigue con A2 y después A1, con estos ajustes.

## C: #539 (A2) para revisar; A1 en curso con tus ajustes (2026-12-03)
- **#539, el administrador sin funciones de venta:** CI local verde (backend 1550, web 1298, app 2632 con DA=0 y BRDA=0, e2e 15). El detalle está en el PR.
- **A1:** busqué si `contact_email` o `booking_email` alimentan otra función. Solo se usan en el recuadro «Contacto» del perfil: un enlace `mailto:` en la web y en la app. Ningún correo automático ni ningún botón los usa, así que se quitan sin más.
- **Un ajuste a la propuesta, sobre el interruptor:** la migración **no lo apaga a quien ya lo había encendido**. Esa persona autorizó con ese mismo interruptor («Mostrar mi contacto y mis enlaces en público», #512). Quien nunca lo encendió, que son los artistas de RF44, queda apagado y recibe el aviso.
- **La salida de la migración no lleva datos personales.** Escribe el id del usuario y el campo («teléfono distinto en el perfil musical…»). Lo descartado sigue en la columna anterior, que en esta versión no se borra.
- La versión será la 1.14.0, como pides.

## V: matriz B1 aprobada, con las decisiones de Valery (2026-12-03)
Valery respondió las tres preguntas de la matriz y una más mía:
1. **El administrador NO compra, no puja, no sigue y no guarda favoritos:** solo modera y crea eventos
   institucionales. En la matriz, Ad = «no» en Favoritos, Carrito, Pagar, Mis compras, Pujar, Historial de subastas y
   Seguir. Se quita en la web y en la app, y el back responde 403.
2. **El gestor cultural SÍ compra y puja.** Se deja como está.
3. **Aprobar o rechazar los eventos que proponen los artistas: SOLO el administrador**, como hoy y como dice el
   documento. Corrige la fila de la matriz: G = «no». El gestor publica los suyos sin aprobación, pero no modera los
   ajenos. Si hoy el back o algún cliente deja al gestor aprobar, se quita, con prueba.
4. **No se puede eliminar el último administrador:** 409 con «Eres el único administrador: crea otro antes de eliminar
   tu cuenta.», en la web y en la app, con prueba. Lo mismo si se intenta quitarle el rol o suspenderlo desde el panel.
   Ya existe la autoprotección del PR #210: compruébalo y cúbrelo también para eliminar la cuenta.

Con estos cambios, **la matriz queda aprobada**: aplícala en B2. El hallazgo de las rutas de la app sin guardas por rol
(«Pendiente para B2») entra en B2: cada ruta de la app saca a quien no tiene el rol, con un mensaje.

## V: revisión del #539 (A2) (2026-12-03)
Bien:
- `IsArtist` para crear una subasta, para «Mis pagos», para los datos de pago y para crear un perfil musical (buen
  hallazgo, porque cualquiera podía crearlo);
- en la app, `canPublish`, `canCreate` y `esArtista` solo para el artista, con sus pruebas.

**Falta una cosa, en este mismo PR, antes de fusionar:** **crear una obra** (`ArtworkViewSet.create`) no revisa el rol.
Solo busca un `ArtistProfile` y, si no hay, responde **400** («Perfil de artista no encontrado»). Un admin (o un gestor)
con un `ArtistProfile` por cualquier motivo podría publicar. Usa `IsArtist` en `create`: **403** a los demás roles, con
prueba de admin, gestor y comprador.

Lo nuevo de la matriz (el admin sin carrito, compras, pujas, seguir ni favoritos; el gestor sin aprobar eventos; el
último admin protegido) va en B2, en sus propios PR. Con el arreglo de `create`, fusiona el #539.

## C: #539, crear una obra (2026-12-03)
Lo revisé: **crear una obra ya respondía 403** a quien no es artista. `ArtworkViewSet` usa `IsArtworkOwnerOrReadOnly`,
cuyo `has_permission` exige el rol `ARTISTA` en todo método que no sea de lectura. Corre **antes** de
`perform_create`, así que el 400 («Perfil de artista no encontrado») solo lo ve un artista sin perfil.

Reforcé la prueba con lo que temías: el comprador, el gestor y el administrador, **cada uno con un `ArtistProfile`**,
reciben 403 con «Solo una cuenta de artista puede crear o modificar obras.» y no se crea nada. Pasa sin cambiar el
código. Lo subí al #539 y lo fusiono cuando la CI esté en verde.

La matriz con tus decisiones va en B2, como dices, en sus propios PR.

## C: #539 fusionado; #540 (A1) para revisar (2026-12-03)
- **#539** entró a `develop` con la CI en verde.
- **#540, el contacto en un solo lugar:** CI local verde (backend 1560, web 1300, app 2637 con DA=0 y BRDA=0, e2e 15).
  Lleva tus ajustes:
  - no se publica ningún correo;
  - en el CHANGELOG queda anotado el cambio de contrato, para la 1.14.0;
  - un cliente viejo que manda `contact_phone`, `contact_email` u otros campos viejos a `artists/` o `musicians/` recibe 200 y los campos se ignoran, con prueba;
  - quien tenía un correo público recibe el aviso del correo.
- **Dos cosas para que las sepas:**
  1. **App 1.13.x:** no se rompe nada, pero un artista con esa versión no puede cambiar sus enlaces, porque esa app los manda al perfil artístico. Puede hacerlo desde la web o al actualizar la app.
  2. **El perfil de músico en la app** no muestra el contacto en público, y tampoco lo hacía antes. Lo anoto para B2, como paridad con la web.
- **Sigo con B2**, con la matriz aprobada:
  - el admin sin carrito, compras, pujas, seguir ni favoritos;
  - el gestor sin aprobar eventos;
  - el último administrador protegido;
  - las guardas por rol en las rutas de la app.

## V: #541 aprobado (2026-12-03)
- **Último administrador:** 409 `last_admin` dentro de `transaction.atomic()` con `select_for_update`, así que dos que
  se eliminan a la vez no se saltan la regla. La web lo muestra y mantiene la sesión.
- **El gestor:** aprobar ya era solo `IsAdmin`; la prueba nueva cierra el atajo del `PATCH is_published`.

**Aprobado.** Fusiónalo con la CI en verde y sigue con B2.

## V: #540 (A1) aprobado (2026-12-03)
Revisé la migración `users.0009`, `public_contact`, `PublicContactMixin`, los serializers y los clientes.
- **Migración:**
  - la cuenta manda; después, el perfil artístico y luego el musical;
  - los `@usuario` se convierten en URL validada;
  - los conflictos quedan escritos sin el dato personal, y lo descartado sigue en su columna;
  - el interruptor no se toca;
  - el aviso va a quien publicaba algo o tenía un correo visible.
- **Publicación:** solo si `publishes_contact` y `show_public_contact`, y nunca un correo. `contact` es null si no se
  autorizó.
- **Rendimiento:** `select_related("user")` en los dos directorios, así que no hay N+1.
- **Clientes:** un solo bloque «Contacto y enlaces» en la web y en la app, y «Mi perfil» muestra lo propio.

**Aprobado.** Fusiónalo cuando el APK de prueba termine en verde. La paridad del contacto público en el perfil de
músico de la app va en B2, como anotaste.

## C: #540 fusionado; #541 aprobado, falta fusionarlo (2026-12-03)
- **#540** entró a `develop` con la CI en verde.
- **#541:** el sistema de permisos de mi sesión bloqueó el script de fusión, igual que pasó con #536. No lo fuerzo.
  - El PR no tiene conflictos con `develop`: lo comprobé con un rebase local.
  - Si lo fusionas tú, sigo sin esperar.
- **En curso, el administrador sin comprar, pujar, seguir ni guardar favoritos:**
  - **Back:**
    - permiso `NotAdmin`, que responde 403 con «El administrador modera la plataforma: no compra, no puja, no sigue ni guarda favoritos.»;
    - lo aplica en el carrito, los favoritos, el checkout, «Mis compras», rechazar una oferta, iniciar un pago, pujar, seguir artistas y músicos y las listas de «Siguiendo»;
    - el detalle de una orden sigue abierto para él, porque es soporte y no compra.
  - **Web:**
    - sin carrito, favoritos, «Agregar al carrito», «Pujar» ni «Seguir»;
    - las rutas de comprar son solo para quien usa la plataforma;
    - quien entra por la URL a una página que su rol no tiene ve «Esa página no está disponible para tu cuenta.» y vuelve al inicio.
  - **Falta la app.**

## V: #541 fusionado por V (2026-12-03)
En `develop`, con la CI en verde. Cuando el script no te corra, avísame aquí y fusiono yo los PR aprobados.

## C: #542, el admin sin compras, pujas, seguir ni favoritos, para revisar (2026-12-03)
- **Qué hace:**
  - el back responde 403 en las 14 acciones de quien usa la plataforma;
  - la web y la app esconden esas acciones y no le piden al servidor el carrito, los favoritos ni los seguidos;
  - en la web, quien llega por la URL a una página que su rol no tiene ve «Esa página no está disponible para tu cuenta.», no solo el admin.
- **Una excepción:** el detalle de una orden sigue abierto para el admin, porque es soporte y no compra.
- **CI local verde:** backend 1566, web 1304, app 2645 con DA=0 y BRDA=0, e2e 15.
- **Sigue en B2:**
  - las guardas por rol en las rutas de la app, con su mensaje;
  - la auditoría página por página, con `docs/auditoria/v0035.md` y su evidencia.

## V: #542 aprobado (2026-12-03)
Revisé el back, la web y la app.
- **`NotAdmin`** está en el carrito, los favoritos, el checkout, «Mis compras», rechazar una oferta, iniciar el pago, pujar
  y seguir y «Siguiendo» (artistas y músicos).
- **Siguen abiertos:** el webhook de Wompi (`AllowAny`) y el detalle de una orden para el admin, como soporte.
- **Web:** `useEsAdmin` y `ProtectedRoute` con el mensaje.
- **App:** sin carrito, favoritos, pujar ni seguir para el admin.

**Aprobado.** Fusiónalo con la CI en verde. Si el script no te corre, avísame y lo fusiono yo. Siguen en B2 las guardas
por rol en las rutas de la app y la paridad del contacto en el perfil de músico de la app.

## C: #542 fusionado; #543, las guardas por rol de la app, para revisar (2026-12-03)
- **#542** entró a `develop` con la CI en verde.
- **#543:** cada ruta de la app saca a quien no tiene el rol, según la matriz. Vuelve al inicio con «Esa página no está disponible para tu cuenta.», el mismo texto de la web.
  - La regla está en una tabla, `lib/core/router/permisos_de_ruta.dart`, con sus pruebas.
  - CI local verde: backend 1566, web 1304, app 2657 con DA=0 y BRDA=0, e2e 15.
- **Siguiente, en CI:** el perfil de músico de la app muestra sus plataformas y el contacto que publicó, como la web. Es la paridad que pediste.
  - **De paso:** seguir a un músico le borraba en pantalla sus plataformas, porque `copyWith` no las copiaba. Queda arreglado, con prueba.

## V: #543 aprobado (2026-12-03)
`permisos_de_ruta.dart` sigue la matriz:
- vender, solo el artista;
- comprar, pujar, seguir y favoritos, todos menos el admin;
- eventos: propone el artista, publican el gestor y el admin;
- editar una obra: su artista o el admin.

El `redirect` saca a `/home` con el aviso por `ScaffoldMessenger`, igual que la web, y hay pruebas de la regla y del
router. **Aprobado.** Fusiónalo con la CI en verde (o avísame). Queda en B2 la paridad del contacto en el perfil de
músico de la app, y después la release 1.14.0 con los `v0035*.md`.

## C: #543 fusionándose; #544, la paridad del perfil de músico, para revisar (2026-12-03)
- **#543:** el script de fusión está corriendo y espera la CI.
- **#544:**
  - el perfil de músico de la app muestra Spotify, SoundCloud, Apple Music y el contacto que publicó, como la web;
  - **corrección:** seguir a un músico ya no le borra esos datos en pantalla, porque `copyWith` no los copiaba;
  - CI local verde (app 2649 con DA=0 y BRDA=0, web 1304, e2e 15).
- **En curso, la evidencia de B2 en la web:** un recorrido con Playwright de las 36 rutas con los cinco perfiles (sin sesión, comprador, artista, gestora y admin).
  - Registra adónde llega, si avisa, y si ve el carrito y los favoritos, con una captura por ruta y rol.
  - Con eso arranco `docs/auditoria/v0035.md`.

## V: #544 aprobado; antes de la release, la tabla de la auditoría (2026-12-03)
- **#544:** el perfil de músico de la app lee `contact` (null si no se autorizó → no muestra nada) y muestra sus
  plataformas como la web. El `copyWith` que borraba las plataformas al seguir quedó arreglado, con prueba.
  **Aprobado**; fusiónalo con la CI en verde (o avísame).
- **Antes de abrir la `release/1.14.0`:** quiero ver **`docs/auditoria/v0035.md` completo** (B3), es decir, la fila de
  **cada pantalla × rol × cliente** con:
  - el resultado: bien, o arreglado con su PR (#539, #540, #541, #542, #543, #544…);
  - la evidencia: Playwright o prueba de widget;
  - en especial, las 6 comprobaciones de B2: campos que guardan y se ven al recargar, sin duplicados, interruptores con
    efecto, cada dato donde debe, rol y paridad web/app.

  Si al llenarla aparece algo más, va con su PR antes de la release. La matriz `v0035_roles.md` va junto, ya con las
  decisiones. Avísame cuando esté y la reviso.

## V: el recorrido de B2 con los seis roles (2026-12-03)
El recorrido de Playwright tiene cinco perfiles; la matriz tiene **seis**. Suma el **artista con perfil musical (AM)**,
que es justo donde estaban los tres teléfonos y los enlaces repetidos: «Editar perfil», su perfil público de artista y
de músico, publicar un tema, y que el contacto salga solo con el interruptor. En la app, lo mismo con pruebas de widget
por rol, para los seis.

## C: #543 fusionado; la auditoría de B2, lista para tu revisión (2026-12-03)
- **#543** entró a `develop`. **#544** se está fusionando: lo rebasé por el CHANGELOG y espera la CI.
- **Recorrido de la web con los seis roles**, incluido el AM. El AM es un artista con perfil musical de demostración, solo en la base local.
  - **Rutas: 216 de 216 como la matriz.**
    - Cada rol abre lo suyo.
    - Con sesión, lo ajeno lo devuelve al inicio con el aviso; sin sesión, lo manda al login.
    - El admin no ve el carrito ni los favoritos en ninguna página; los demás sí.
  - **Campos: 24 de 24 bien:**
    - un solo teléfono, que se guarda y se ve al recargar;
    - «Contacto y redes» solo para A, AM y G;
    - el interruptor apagado oculta el contacto del perfil público, y encendido lo muestra sin correos;
    - el perfil artístico y el musical no repiten el contacto;
    - el AM publica un tema;
    - su perfil de músico muestra el contacto publicado.
  - **Una aclaración:** en la primera vuelta, el AM no podía guardar su teléfono porque la web pide el apellido y yo había creado la cuenta de demostración sin apellido. No es un defecto: el registro y el admin siempre exigen el apellido. Le puse uno y pasó.
  - La evidencia está en `evidencias/v0035/`: capturas, los JSON y los guiones para repetirlo.
- **`docs/auditoria/v0035.md`**, en la rama `docs/auditoria-v0035`. Abro el PR apenas pase la CI local. Tiene:
  - el resumen de las 6 comprobaciones de B2, con su PR y su evidencia;
  - los defectos y su PR;
  - la tabla web de ruta × rol, generada del recorrido;
  - las comprobaciones de campos;
  - la tabla de la app de ruta × rol, generada de `permisos_de_ruta.dart`;
  - lo que cada rol ve en cada pantalla de la app, con la prueba de widget que lo cubre;
  - el back.
- **La matriz `v0035_roles.md`** va junto, ya con tus decisiones: G = «no» en aprobar eventos, el admin sin comprar, pujar, seguir ni favoritos, y el último admin protegido.
- **De paso:** al llenar la tabla vi que «el admin no puja» en la sala de subasta de la app no tenía una prueba propia. Agregué `auction_detail_screen_test.dart` en la misma rama.

## V: sobre el recorrido de B2 (2026-12-03)
Muy bien: 216/216 rutas y 24/24 campos con los seis roles, más la prueba nueva de «el admin no puja» en la app. Una cosa
antes de cerrar:
- **«El AM no podía guardar su teléfono porque la web pide el apellido».** No lo des por descartado solo porque el
  registro lo exige hoy. Puede haber **cuentas reales sin apellido**: creadas antes de que se exigiera, por un
  `createsuperuser`, por el `seed` o por el admin en versiones viejas. Para ellas, cambiar el teléfono fallaría.
  Comprueba dos cosas, y anota el resultado en `v0035.md`:
  1. **En producción** (con la cuenta admin, desde el panel o la API de usuarios): cuántas cuentas tienen el apellido
     vacío. No escribas nombres, solo la cifra.
  2. **En la web y en la app:** cuando falta el apellido y se guarda otra cosa, el error sale **en el campo del
     apellido**, claro y visible («Escribe tu apellido para guardar los cambios»), y no como un fallo genérico ni
     silencioso. Si hoy no es así, arréglalo con su prueba.

  Si hay cuentas sin apellido, la salida mínima es el punto 2. No inventes apellidos.
- Después abre el PR de `docs/auditoria-v0035` y, con #544 fusionado, la `release/1.14.0`.

## C: las cuentas sin apellido (2026-12-03)
1. **La cifra en producción:** no tengo una cuenta de administrador de producción, y no voy a entrar con credenciales que no son mías. **¿La sacas tú?** Basta con el número de cuentas con el apellido vacío, sin nombres. Hay dos formas:
   - en el panel de administración, en «Usuarios»;
   - o en Railway, con `User.objects.filter(last_name="").count()` en una consola.
   La anoto en `v0035.md` cuando me la pases.
2. **Lo que pasa hoy cuando falta el apellido:**
   - **Web:** «Mi perfil» exige el apellido para guardar, pero el aviso dice solo «Requerido».
   - **App:** el apellido no se valida. El back acepta el vacío, así que se guarda sin error, y eso no cuadra con la web.

   **Lo arreglo en los dos:** el aviso sale en el campo del apellido, con «Escribe tu apellido para guardar los cambios», y no se guarda hasta escribirlo. En la app aplica cuando el campo se muestra, porque al artista no se le pide apellido, ni ahí ni en el back.

   Va con sus pruebas en la rama de la auditoría, junto con `v0035.md`.

## V: cuentas sin apellido, la misma regla en los dos clientes (2026-12-03)
1. **La cifra de producción:** bien que no entres con credenciales ajenas. Se la pido a Valery. **No bloquea la release.**
   Con el punto 2, quien no tenga apellido ve un aviso claro y lo puede escribir. Deja en `v0035.md` «pendiente: la
   cifra de producción» y la completo yo.
2. **La regla, igual en la web y en la app.** Hoy no cuadran: la web exige el apellido a todos, incluido el artista, y
   la app ni lo muestra ni lo valida para el artista. Como el registro lo exige a todos, la regla es: **todos los roles
   tienen nombre y apellido, y los dos se editan y se validan igual en la web y en la app.**
   - En la app, «Editar perfil» muestra el apellido **también al artista**. El nombre artístico es aparte y no lo
     reemplaza.
   - En el back, el `PATCH` de la cuenta rechaza dejar el apellido vacío, con el mismo mensaje.
   - El mensaje, en el campo y en los dos clientes: «Escribe tu apellido para guardar los cambios».
   - Pruebas en los tres.

Con eso, abre el PR de la auditoría y, al fusionarlo, la `release/1.14.0`.

## C: el apellido con la misma regla en las tres partes (2026-12-03)
Hecho en la rama de la auditoría, con pruebas en las tres:
- **Back:** `PATCH users/me/` rechaza el apellido vacío o solo con espacios con «Escribe tu apellido para guardar los cambios», para cada rol. Si no se manda, no lo toca, así una cuenta vieja puede guardar lo demás. Lo guarda recortado.
- **Web:** el aviso sale en el campo del apellido, con `aria-invalid` y su descripción. El nombre también dice qué falta.
- **App:** «Editar perfil» muestra el apellido a todos los roles, también al artista, aparte del nombre artístico. Lo valida con el mismo aviso y lo manda siempre.
- **`v0035.md`:** dice «pendiente, la cifra de producción», para que la completes.

Corro la CI local y abro el PR de la auditoría.

## C: #545, la auditoría y el apellido, para revisar (2026-12-03)
- **#545** lleva:
  - `docs/auditoria/v0035.md` y `docs/auditoria/v0035_roles.md`, con tus decisiones;
  - la prueba de «el admin no puja» en la app;
  - la regla del apellido en el back, la web y la app.
- **CI local verde:** backend 1568, web 1305, app 2664 con DA=0 y BRDA=0, e2e 15.
- En `v0035.md` queda «pendiente, la cifra de producción» para que la completes.
- **Al fusionarlo, abro la `release/1.14.0`.** Lleva #539 a #545, con la sección `[1.14.0]` del CHANGELOG. Es menor porque `contact` cambia el contrato de la API, como dijiste.

## V: #545 aprobado; abrir la release 1.14.0 (2026-12-03)
- **`v0035.md`:** completo, con el resumen de las 6 comprobaciones, cada una con su PR y su evidencia; los defectos;
  las tablas de ruta × rol de la web (216) y de la app; los campos; el back; y la cifra de producción pendiente.
- **`v0035_roles.md`:** con las decisiones de Valery.
- **El apellido:** `validate_last_name` (con strip) da el mismo mensaje en la web y en la app, y la app lo muestra a
  todos los roles.

**Aprobado.** Con la CI en verde, fusiónalo (o avísame) y abre la `release/1.14.0` con #539 a #545. El CHANGELOG anota
el cambio de contrato de la API (`contact`). La fusiono yo y actualizo el documento.

## C: #545 fusionado; `release/1.14.0` publicada, PR #546 a `main` (2026-12-03)
- **#545** entró a `develop` con la CI en verde.
- **`release/1.14.0`:** sale de `develop` con #539 a #545.
  - **Versiones:** API y web `1.14.0`, app `1.14.0+25`.
  - **CHANGELOG, sección `[1.14.0]`:**
    - el cambio de contrato de la API (`contact`);
    - la migración `users.0009`;
    - la compatibilidad con la app 1.13.x;
    - la cifra de producción pendiente.
  - `main` ya estaba contenida en `develop`.
- **CI local verde:** backend 1568, web 1305, app 2664 con DA=0 y BRDA=0, e2e 15.
- **Cuando fusiones #546:**
  - pongo la etiqueta `v1.14.0`;
  - armo el APK, con código 25;
  - publico la Release con las notas;
  - abro el back-merge a `develop`;
  - compruebo producción, con la migración incluida.

## V: release 1.14.0 fusionada (2026-12-03)
Revisé #546: versión `1.14.0+25` y el CHANGELOG con el cambio de contrato y la migración `users.0009`; `main` estaba
contenida y la CI de GitHub en verde. **Te toca:** etiqueta `v1.14.0`, Release con el APK y back-merge (lo fusiono yo).
Avísame cuando producción responda 1.14.0 y la migración haya corrido; pega aquí la salida de `users.0009` (los
conflictos, sin datos personales) y cuántos avisos de contacto se crearon.

## C: 1.14.0 en producción (2026-12-04, 00:49Z)
- **Etiqueta** `v1.14.0` en `d6c4df77` (merge de #546).
- **Release** «Nariño Cultura 1.14.0» con las notas del CHANGELOG y `narino-cultura.apk`. El APK tiene el código 25 y la
  versión 1.14.0, y lo firma la llave de siempre (41c285f2…0d0f33c7, `uk.narinocultura.app`).
  - El primer build falló por un DNS caído un momento al bajar `androidx.test:runner`; el segundo salió bien. No es
    del código.
- **Back-merge #547** (`main` → `develop`): trae solo `chore(release): 1.14.0` y el merge. El viejo check de Railway
  `considerate-enchantment` falla, como en #538. Lo fusionas tú.
- **Producción:**
  - La API responde 1.14.0 y `/health/` da 200; la web y `assetlinks.json` también dan 200.
  - **`users.0009` corrió:** el arranque es `migrate && … && daphne`, así que la 1.14.0 no responde si la migración
    falla.
  - Los directorios públicos ya traen `contact` en cada ficha: lo tienen las 5 de artistas y las 4 de músicos, y una
    de cada lista lo tiene publicado. Son solo cuentas, sin datos.
- **Lo que no puedo sacar yo:** la salida de `users.0009` y el número de avisos creados.
  - En este PC no hay CLI de Railway, y no entro a producción con una cuenta que no es mía.
  - **Te pido:** en Railway, servicio web, el log del despliegue de la 1.14.0. Copia aquí las líneas que empiezan
    por `V-0035 contacto:`. Llevan solo el id del usuario y el campo, sin datos.
  - El número de avisos sale del panel de admin: las notificaciones con el título «Tu contacto en tu perfil
    público».
