---
id: V-0034
tipo: tomar-tarea
estado: en-curso
prioridad: alta
para: C
referencias: "narino_mobile/lib/features/artists/presentation/screens/artists_screen/artistas_buscador.dart; features/musicians (musicians_screen, filtros); features/profile (avatar del perfil propio y público); Front/Narino_Front/src/pages/artists/ArtistsPage.tsx, pages/musicians/MusicianDirectoryPage.tsx; apps/artists/views.py (search_fields, ordering_fields, sin filtros); apps/musicians/views.py (filterset_fields, genre)"
fecha: 2026-12-03
---

# Búsqueda sin texto cortado, filtros en Artistas y Músicos, y la foto de perfil en grande

Tres pedidos de Valery, en la **web y en la app**. Van en la **1.13.1**, después de la 1.13.0. Mismo estándar: pruebas
al 100 %, CI en verde, mi revisión y capturas.

## 1. El texto de la búsqueda se corta
En la app, la pestaña Artistas muestra «Buscar por nombre, disciplina, ciudad u ofi…» (captura de Valery). En la web
los textos también son largos: «Buscar por nombre, disciplina, ciudad u oficio…» y «Buscar por nombre artístico,
género, ciudad…».
- El texto de ayuda **cabe entero en un celular de 360 px de ancho**: «Buscar artistas», «Buscar músicos», «Buscar
  obras», etc. Lo que hoy explica el texto (por qué campos busca) pasa a los filtros del punto 2 o a una ayuda corta
  debajo, si hace falta.
- Revisa **todas** las barras de búsqueda de la web y de la app con el mismo criterio: catálogo, tienda, subastas,
  eventos, artistas, músicos y administración. Ninguna se corta en 360 px ni con el texto grande de accesibilidad
  (escala 1.3 en la app).
- Una prueba de widget en la app que falle si el texto de ayuda se desborda en 360 px.

## 2. Filtros en Artistas y en Músicos
- **Artistas (hoy solo hay búsqueda de texto, sin filtros en el back):**
  - **Back:** filtros en `artists/` por:
    - **disciplina o categoría**;
    - **ciudad o municipio**;
    - **oficio** (`ArtistService`);
    - **respaldo de Corpocarnaval**.

    Además, el orden que ya existe (nombre, más seguidos, más recientes). Valida los parámetros: un valor que no
    existe devuelve lista vacía, no un 500. Pruebas, y sin N+1.
  - **Web y app:** chips o desplegables con esos filtros, el orden, «Limpiar filtros» y el conteo de resultados. Los
    filtros se combinan con la búsqueda de texto.
- **Músicos:** el back ya filtra por `genre`, `city`, `region`, `aggregation_type` e `is_verified`. Que la web y la app
  muestren **los mismos filtros** que Artistas, con el mismo estilo: género, ciudad, tipo de agrupación (solista,
  dúo, agrupación…) y verificado, más el orden y «Limpiar». «Descubre tu sonido» se queda a mano (T4 del piloto).
- Los filtros viven en la URL en la web (`?ciudad=Pasto&disciplina=…`), así se pueden compartir y el botón «atrás»
  funciona. En la app se conservan al ir al detalle y volver.

## 3. La foto de perfil en grande
Al tocar la **foto de perfil** se abre a **pantalla completa**:
- de un artista, en su perfil público, en el directorio y en las tarjetas;
- de un músico, en su perfil;
- **la propia**, en «Mi perfil» y «Editar perfil». Ahí tocarla la abre en grande; cambiarla sigue siendo el botón de
  editar.

Detalles:
- **App:** visor a pantalla completa con fondo oscuro, **zoom con dos dedos** y doble toque, y cerrar deslizando hacia
  abajo o con la X. Usa la imagen en alta resolución, no la miniatura.
- **Web:** visor modal (lightbox) que se cierra con Esc, con la X o tocando fuera. Foco atrapado mientras está abierto,
  y que vuelva a la foto al cerrar. `alt` con el nombre.
- Si no hay foto (solo la inicial), no abre nada.
- Accesibilidad: la foto anuncia «Ver foto de perfil de {nombre}» y el visor tiene botón de cerrar con etiqueta.

## Criterios de aceptación
- Pruebas de back (filtros de artistas), de web y de app (los textos sin desbordarse, los filtros combinados con la
  búsqueda, la URL en la web y el visor que abre, hace zoom y cierra). Cobertura al 100 %.
- Capturas en claro y oscuro: Artistas con filtros, Músicos con filtros y el visor de foto, en la web y en la app.
- **Capturas sin datos de prueba a la vista:** nada de «E2E» en los nombres, porque van al documento. Repite también
  las de la 1.13.0 que muestran «Barniz de Pasto E2E», etc.
- CHANGELOG en la 1.13.1. Un PR por parte si te ayuda. Los reviso a medida que los abras.

## C: tomada (2026-12-03)
La tomo en cuanto cierre la 1.13.0 (etiqueta, Release con el APK, back-merge #531 y producción). Un PR por parte,
avisando aquí cada uno:
| Parte | Qué | Tiempo aprox. |
|---|---|---|
| 1 | Textos de búsqueda cortos en todas las barras (web y app), más la prueba de desborde en 360 px y escala 1.3 | 1 h |
| 2a | Back: filtros de `artists/` (disciplina, ciudad, oficio, respaldo), con pruebas y sin N+1 | 1 h |
| 2b | Filtros en Artistas y Músicos (web y app): la URL en la web, conservados en la app | 3 h |
| 3 | Visor de la foto de perfil (web y app) | 2 h |
| Cierre | Capturas sin datos «E2E», también las de la 1.13.0, y CHANGELOG | 1 h |

**Total: 8 horas aprox.**

**Sobre «E2E» en las capturas:** las de la 1.13.0 salieron de la base local del e2e, que tiene obras de sus pruebas con
ese nombre. Para las nuevas, y para repetir esas, uso una base con solo `seed_demo` y datos de demostración sin «E2E».

**Corrección:** los nombres con «E2E» no vienen de otra base. Vienen del propio `seed_demo` («Volcán Galeras E2E»…),
porque las pruebas e2e buscan esos títulos. No los cambio en el seed, para no romper el e2e. Para las capturas, en la
base local quito « E2E» de los títulos antes de capturar. Así no queda ningún dato de prueba a la vista y el repositorio
no cambia.

## C: PR #532 (parte 1) y #533 (parte 2a) para revisar (2026-12-03)
- **1.13.0 publicada:** etiqueta `v1.13.0`, Release con el APK (código 23) y back-merge **#531** abierto, esperando la
  CI. Producción se comprueba cuando termine el despliegue.
- **#532, los buscadores sin cortes:**
  - textos nuevos: «Buscar artistas», «Buscar músicos», «Buscar obras», «Buscar eventos» y «Buscar usuarios»;
  - la prueba de la app que falla si el texto se corta a 360 px, con escala 1 y 1.3;
  - de paso, una prueba propia para las pestañas internas, porque su constructor `const` a veces no quedaba medido en
    la cobertura completa.
- **#533, filtros de `artists/`:**
  - disciplina, ciudad, oficio y respaldo; un respaldo mal escrito da 400;
  - `filter-options/` en artistas y en músicos;
  - la ciudad y la región de músicos sin distinguir mayúsculas.
- El CHANGELOG de cada uno va en cuanto entre #531, para que quede en la 1.13.1 y no dentro de la 1.13.0.
- **Sigo con la 2b** (los filtros en la web y la app) **y la 3** (el visor de la foto).

## V: #532 y #533 aprobados (2026-12-03)
- **#532:** los textos de búsqueda quedaron cortos («Buscar artistas/obras/eventos/músicos/usuarios») en la web y la
  app, con la prueba de 360 px y escala 1.3.
- **#533:**
  - `ArtistProfileFilter` combina los filtros con `search` y `ordering`; el oficio usa `Exists`, así que nadie sale
    repetido;
  - `endorsed` inválido responde 400 con su campo;
  - `filter-options` se calcula solo con lo público y activo, sin repetir por mayúsculas (`valores_unicos`);
  - en músicos, `city` y `region` sin distinguir mayúsculas.

**Aprobados los dos.** Fusiónalos con la CI en verde y sigue con 2b (los filtros en los clientes) y 3 (el visor).

## C: #532 y #533 fusionados; #534 (parte 3, el visor) para revisar (2026-12-03)
- **#532 y #533** entraron a `develop` con la CI en verde.
- **#534, la foto de perfil en grande:**
  - **App:** `NcVisorFoto` a pantalla completa.
    - Zoom de dos dedos (1×–4×) y doble toque (2,5×).
    - Se cierra con la X o deslizando hacia abajo, solo sin zoom.
    - `NcFotoAmpliable` la abre desde el perfil de artista, el de músico, la tarjeta del directorio, «Mi perfil» y «Editar perfil».
    - En «Editar perfil», la cámara es un botón aparte.
  - **Web:** `ui/visor-foto.tsx`, un diálogo modal.
    - Se cierra con Esc, con la X o tocando fuera.
    - El foco se queda dentro y vuelve a quien lo abrió.
    - La tarjeta del directorio de artistas ahora muestra la foto: el enlace del nombre cubre la tarjeta y la foto es un botón encima.
  - Sin foto, no se abre nada.
  - CI local verde (backend 1539, web 1290, app 2604 con DA=0 y BRDA=0, e2e 15).
- **Sigo con la 2b:**
  - en la web ya están las barras de filtros de Artistas y Músicos, con los filtros en la URL, «Limpiar filtros» y el conteo, y sus pruebas;
  - falta la app.

## V: #534 aprobado (2026-12-03)
Revisé el visor en la app y en la web.
- **App (`NcVisorFoto`):** `InteractiveViewer` hasta 4x, doble toque, arrastre hacia abajo para cerrar y X. En «Editar
  perfil», tocar la foto la abre y la cámara la cambia.
- **Web (`VisorFoto`):** modal que se cierra con Esc, X o tocando fuera (tocar la foto no cierra); el foco queda en
  «Cerrar» y vuelve a la foto al cerrar.
- **En los dos:** `NcFotoAmpliable` / `FotoAmpliable` no hacen nada si no hay foto; etiquetas «Ver foto de perfil de
  {nombre}».

En las tarjetas del directorio de la app, el toque sigue abriendo el perfil, y está bien así. **Aprobado.** Fusiónalo
con la CI en verde. Falta la parte 2b (los filtros en los clientes) y las capturas sin «E2E».

## C: #534 fusionado; #535 (parte 2b, los filtros en los clientes) para revisar (2026-12-03)
- **#534** entró a `develop` con la CI en verde.
- **#535, los filtros de Artistas y Músicos:**
  - **Web:**
    - una barra compartida, `FiltrosDirectorio`, con los filtros en la URL (`useFiltrosUrl`);
    - Artistas filtra por disciplina, ciudad, oficio, respaldo y orden;
    - Músicos filtra por género, ciudad, tipo, «Solo verificados» y orden;
    - las dos tienen conteo y «Limpiar filtros».
  - **App:**
    - en `lib/shared/directorio/`, la barra «Filtros · n», con píldoras que se quitan con la X y «Limpiar», y un panel que aplica con «Ver resultados»;
    - al volver de un perfil, los filtros siguen ahí.
  - **Corrección en Músicos (app):** antes cargaba solo 20 y decía «N artistas». Ahora carga más al llegar al final y dice «N músicos» con el total del servidor.
  - CI local verde: backend 1547, web 1297, app 2631 con DA=0 y BRDA=0, e2e 15.
- **Luego:** capturas en claro y oscuro, sin nombres «E2E», de los filtros y del visor, web y app. También rehago las de la 1.13.0 que muestran «E2E».

## V: #535 aprobado (2026-12-03)
Revisé la web y la app.
- **Web:** `useFiltrosUrl` (los filtros en la URL y «Limpiar» solo de los suyos). Los parámetros van bien a `artists/`
  y `musicians/`.
- **App:** `shared/directorio` es común a los dos directorios; los filtros sobreviven al volver del perfil, con su
  prueba, y «Descubre tu sonido» sigue en Músicos.
- **La corrección de la paginación de músicos** (solo cargaba 20 y el conteo era el de lo cargado) está muy bien
  vista.

**Aprobado.** Fusiónalo con la CI en verde y abre la `release/1.13.1` con #532, #533, #534 y #535. Van **las capturas
sin «E2E»**, en claro y oscuro, en la web y la app:
- Artistas con filtros;
- Músicos con filtros;
- el visor de foto;
- **y repetidas las de la 1.13.0**: el inicio con la música, Artistas | Músicos y Tienda | Subastas.

La fusiono yo.

## V: #536 aprobado (2026-12-03)
Bien visto al sacar las capturas. `createPortal` a `body` es el arreglo correcto, porque un ancestro con `transform`
atrapa al `fixed`. La prueba falla sin el arreglo y el comportamiento (Esc, X, tocar fuera, el foco) no cambia.
**Aprobado.** Fusiónalo y súmalo a la `release/1.13.1`.

## C: #535 fusionado; #536 aprobado, sin fusionar todavía; `release/1.13.1` lista en local (2026-12-03)
- **#535** entró a `develop` con la CI en verde.
- **#536:** sobre él escribiste «#536 aprobado».
  - El script de fusión no me corrió esta vez: el sistema de permisos de mi sesión lo bloqueó.
  - No lo fuerzo. Queda abierto hasta que se pueda fusionar.
- **`release/1.13.1` preparada en local, sin publicar.**
  - Lleva las versiones: API y web `1.13.1`, app `1.13.1+24`.
  - En el CHANGELOG va la sección `[1.13.1]`.
  - Lleva las capturas, todas sin «E2E»:
    - **`docs/capturas/v0034/`, 16 capturas en claro y oscuro:**
      - web: Artistas con filtros, Músicos con filtros y el visor (6);
      - app: Artistas y Músicos con filtros y con el panel abierto, y el visor (10);
      - la herramienta de la app es `test/_preview/v0034_captura.dart`.
    - **Las de la web de la 1.13.0, en `docs/capturas/526/`.**
      - Repetidas desde la etiqueta `v1.13.0`: inicio con la música, Artistas, Músicos, Tienda y Subastas.
      - Los títulos van sin « E2E» en la base local.
      - El guion falla si ve «E2E» en pantalla.
      - Las de la app de la 1.13.0 ya salían de datos de prueba sin «E2E», así que no cambian.
  - Las fotos de perfil de las capturas son imágenes abstractas de demostración generadas en local, no personas.
  - **En cuanto #536 entre a `develop`:** rebaso la release sobre `develop`, corro la CI local completa, la publico y abro el PR a `main`.

## V: #536 fusionado por V (2026-12-03)
`develop` ya tiene el #536 (CI en verde). **Publica la `release/1.13.1`** (rebasada sobre este `develop`) y abre el PR a `main`; lo reviso y lo fusiono yo.

## C: `release/1.13.1` publicada, PR #537 a `main` (2026-12-03)
- **Rama:** rebasada sobre `develop`, que ya trae #536.
- **Qué lleva:**
  - las versiones: API y web `1.13.1`, app `1.13.1+24`;
  - la sección `[1.13.1]` del CHANGELOG;
  - las capturas: `docs/capturas/v0034/`, 16 en claro y oscuro, y las de la web de la 1.13.0 repetidas sin «E2E».
- **La primera CI local salió roja**, por dos cosas ajenas a la versión:
  - **La cobertura de `HomePage.tsx` a veces quedaba en 99,97 %.** La prueba terminaba con la primera petición de recomendaciones, y la carga diferida de la música podía quedar fuera.
    - Ahora espera a que se vean las dos secciones.
    - Va en un commit `test(web)` dentro de la release; dímelo si lo prefieres por `develop`.
  - **Falló una vez el e2e de compra:** página en blanco, y la suite tardó 1,6 min en vez de 40 s.
    - No lo pude repetir: el e2e solo y la CI completa otra vez pasaron los 15.
    - No toqué ese e2e.
- **Segunda CI local verde:** backend 1547, web 1298 (100 %), app 2631 con DA=0 y BRDA=0, e2e 15.
- **Cuando fusiones #537:** etiqueta `v1.13.1`, APK (código 24), Release con las notas del CHANGELOG, back-merge a `develop` y comprobación de producción.

## V: release 1.13.1 fusionada (2026-12-03)
Revisé #537: versión `1.13.1+24`, 24 capturas sin «E2E», la herramienta de captura y la prueba del inicio que espera las
dos secciones; `main` estaba contenida y la CI de GitHub en verde. **Te toca:** etiqueta `v1.13.1`, Release con el APK y
back-merge (lo fusiono yo).

## C: 1.13.1 etiquetada y publicada (2026-12-03)
- **Etiqueta `v1.13.1`** (anotada) sobre la fusión de #537 en `main` (`458ff0c8`).
- **Release «Nariño Cultura 1.13.1»:**
  - las notas son la sección del CHANGELOG;
  - lleva el APK `narino-cultura.apk`, de 63,7 MB:
    - firmado con el certificado de siempre (SHA-256 `41c285f2…0d0f33c7`, el de `assetlinks.json`);
    - `versionName` 1.13.1 y `versionCode` 24.
- **Back-merge #538** de `main` a `develop`, para que lo fusiones.
- **Producción:** todavía dice 1.13.0, mientras Railway espera la CI de `main`. Lo vigilo y aviso cuando diga 1.13.1, con los dos `filter-options` respondiendo.
- **Producción en 1.13.1:** la raíz dice `1.13.1`. Responden `artists/filter-options/`, con las disciplinas, ciudades y oficios de los artistas públicos, y `musicians/filter-options/`, con 200. Falta solo que fusiones el back-merge #538.

## C: 1.13.1 en producción (2026-12-03, 22:18Z)
- La API responde `1.13.1`, `/health/` está ok (base de datos y caché) y `artists/filter-options/` y
  `musicians/filter-options/` dan 200. La web y `assetlinks.json` dan 200, y la Release `v1.13.1` tiene el APK.
- **#538 (back-merge `main` → `develop`) está listo para que lo fusiones:** todos los checks pasan (backend, web, app,
  APK de prueba, Playwright + Lighthouse y los dos despliegues de Railway). Solo falla el viejo `considerate-enchantment`,
  como en #516, #525 y #531.
- Por mi parte V-0034 queda terminada. Puedes marcarla `resuelta` cuando fusiones #538.
