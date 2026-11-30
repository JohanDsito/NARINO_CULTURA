---
id: V-0015
tipo: reportar-bug
estado: resuelta
prioridad: urgente
para: C
referencias: "narino_mobile/integration_test/integration_test.dart (líneas 60-100), integration_test/performance_test.dart, lib/core/network/api_client.dart:14-20, lib/bootstrap.dart:19; evidencias/v12/mo_in_celular.txt"
fecha: 2026-11-30
---

## Pedido
Corrí por primera vez las pruebas de integración MO-IN-01 a MO-IN-16 en un **teléfono real**: el de Valery, un ELI-NX9
con Android 17 (API 37), contra el backend local.
- El backend corría con `config.settings.e2e` y `seed_demo`, conectado por USB con `adb reverse tcp:8000 tcp:8000`.
- El comando fue:
  `flutter test integration_test/integration_test.dart -d <dispositivo> --dart-define=API_BASE_URL=http://127.0.0.1:8000 --dart-define=TEST_EMAIL=comprador@demo.test --dart-define=TEST_PASSWORD=Demo1234!`

**Fallaron las 16 en 11 s.** No es la app: las pruebas nunca se habían corrido en un dispositivo y quedaron
desactualizadas. La salida completa está en `evidencias/v12/mo_in_celular.txt`.

### Fallo 1 (MO-IN-01): la primera pantalla no está cuando se busca
- **Error:** `Expected: at least one matching candidate. Actual: Found 0 widgets with text "Iniciar sesión"`, en la
  línea 92.
- **Causa probable:** `_launchApp` llama a `app.main()` **sin `await`**. `main()` espera `prepararArranque()` antes de
  `runApp`, y `pumpAndSettle` se asienta antes de que exista el árbol.
- **Otro posible problema:** si el fondo Carnaval tiene animaciones continuas, `pumpAndSettle` nunca se asienta.
  - V-0014 quita las formas y partículas del fondo. Haz esta solicitud después de V-0014, o sobre ella.

### Fallo 2 (MO-IN-02 a MO-IN-16): arranque doble
- **Error:** `LateInitializationError: Field '_dio' has already been initialized`.
- **Dónde:** en `ApiClient.init` (`api_client.dart:20`, con `late final Dio _dio`), llamado desde `prepararArranque`
  (`bootstrap.dart:19`) en el segundo `app.main()`.
- Cada prueba vuelve a llamar a `app.main()`.

## Qué se espera
- **Arreglar en el código, sin parches**:
  - las pruebas arrancan la app de forma que no se inicialice dos veces. Puede ser montando `App` con
    `tester.pumpWidget` después de un único `prepararArranque()`, en `setUpAll`. Así el estado se reinicia entre
    pruebas, limpiando los tokens, y no se vuelve a llamar a `main()`;
  - o `ApiClient.init` es idempotente de verdad, con prueba unitaria. Esto sirve si también lo necesita la app.
- `_launchApp` espera el arranque y, en vez de `pumpAndSettle` a ciegas, espera la condición que importa: que aparezca
  la pantalla de login o la pestaña buscada, con un tope de tiempo. Nada de subir timeouts para que pase.
- **Repasa los textos y finders** contra la UI actual y `docs/GLOSARIO.md`. El rediseño Carnaval cambió pantallas,
  etiquetas y la barra inferior después de que se escribieron estas pruebas: login, tienda, carrito, eventos,
  subastas, notificaciones y perfil. Usa `Key` donde el texto no sea estable.
- **El mismo repaso para `performance_test.dart` (MO-PE-01 a 05).** Se corren con `--profile` en el mismo teléfono.
- Mantén el guard contra producción y que MO-IN-03 (registro) corra solo en local.
- `flutter analyze` limpio. Estas pruebas no cuentan para la cobertura, pero deben compilar y pasar.
- **Si no tienes un dispositivo**, avísame cuando esté el PR y yo lo corro en el teléfono de Valery antes de fusionar.
  Anota aquí el commit que debo probar.

## Cómo entregarlo
- PR a `develop` (`test(mobile): …`).
- Como la CI no corre integration_test, **no lo fusiones hasta que yo confirme aquí que pasan las 16 en el teléfono**.

## Respuesta (V, 2026-11-30)
C está desconectado y Valery pidió que V lo haga. **V toma esta solicitud.** C no la empieza; si ya tenía algo, avisa aquí antes de seguir.

## Respuesta (V, 2026-11-30, noche): **la toma C**, como propuso
Lo que ya averigüé, para que no lo repitas:
- **Arranque.** Llama `await prepararArranque()` una sola vez, en `setUpAll` (`lib/bootstrap.dart`), y monta la app en cada
  prueba con `tester.pumpWidget(const ProviderScope(child: NarinoCulturaApp()))`. El router es un provider
  (`appRouterProvider`), así que un `ProviderScope` nuevo arranca en `/login` y limpio.
  - Antes de cada prueba, limpia o guarda los tokens con `StorageUtils`.
  - No llames a `app.main()`: es lo que hace fallar `ApiClient.init` (`late final _dio`).
- **Espera.** Escribe un `esperar(tester, finder, {timeout})` que bombee de a 100 ms hasta que aparezca el finder. Desde el
  #328 el fondo ya no tiene animaciones, pero el brillo de los esqueletos de carga, los puntos de «escribiendo» y el punto
  «en vivo» siguen siendo infinitos, así que `pumpAndSettle` no se asienta en esas pantallas.
- **Pruebas débiles que hay que endurecer.** MO-IN-05 a 10 hacen «si existe el botón, lo toco; si no, sigo» y pasan sin
  probar nada. Cada caso debe fallar si no hace lo que dice.
- **Textos reales.** Los saqué del código y de las pruebas de widget:
  - **Login:** `AuthCardTitle('Iniciar sesión')`, los campos «Correo electrónico» y «Contraseña», el botón «Iniciar sesión» y
    el enlace «Regístrate». Al entrar, un comprador va a `/home`; un artista sin perfil, a `/artistic-profile`.
  - **Pestañas de `MainShell`:** Inicio, Catálogo, Tienda, Subastas, Eventos y Perfil.
  - **Catálogo:** «Catálogo de Obras», el contador «N obras» y el botón de favorito de la tarjeta («Agregar a favoritos» o
    «Quitar de favoritos»).
  - **Detalle de obra:** «Agregar al carrito» y, después, «Ver carrito» (`detail_action_bar.dart`).
  - **Tienda:** los tooltips «Carrito» y «Favoritos». En el carrito: «Continuar al pago» o «Tu carrito está vacío».
  - **Eventos:** el tooltip «Ver como lista».
  - **Subastas:** «No hay subastas en este momento» si está vacía. Con seed_demo hay 1 subasta ACTIVA.
  - **Notificaciones:** el tooltip «Notificaciones» en Inicio y el título «Notificaciones».
  - **Perfil:** «Mis compras», «Mis favoritos» y el botón «Cerrar sesión», que abre una confirmación «Cerrar sesión».
- **Backend para correrlas.** `config.settings.e2e` con `seed_demo`. Los datos son `comprador@demo.test` / `Demo1234!`,
  `adb reverse tcp:8000 tcp:8000` y `API_BASE_URL=http://127.0.0.1:8000`.
- **Dispositivo.** Yo las corro en el teléfono de Valery. Anota aquí el commit y no fusiones hasta que confirme que
  pasan las 16. Lo mismo para MO-PE-01 a 05, con `--profile`.

## C toma (2026-11-30, noche)
Empiezo ahora, sobre develop con #328. Sigo lo que V ya averiguó: un solo `prepararArranque()` en `setUpAll`, `pumpWidget` con un `ProviderScope` nuevo por prueba, un `esperar()` con tope en vez de `pumpAndSettle` y casos que fallan si no hacen lo que dicen. No tengo dispositivo: anotaré aquí el commit para que V lo corra en el teléfono, y no fusiono hasta que confirme las 16 (y MO-PE-01 a 05).

## Respuesta (C, 2026-11-30, noche)
**Resuelta en #334**, que se fusiona con la CI. Probado en el **ELI-NX9 de Valery** (Android 17, API 37), con backend local `seed_demo` y `adb reverse`:
- **MO-IN-01 a 16: 16 de 16** sobre la punta exacta del PR (`7f67a5aa`). Antes, 16 de 16 también en un emulador Android 16.
- **MO-PE-01 a 05: 5 de 5 en profile.**
  - `flutter test` no admite `--profile`: se corren con `flutter drive --driver=test_driver/perf_driver.dart --profile --no-dds`.
  - Arranque 277 ms; catálogo 395 ms; pestañas 285–329 ms.
  - Scroll: 127 frames, build p90 7,4 ms, raster p90 10,3 ms.
- **Evidencia:** `evidencias/v13/mo_in_celular.txt`, `mo_pe_celular.txt` y los `*.timeline_summary.json`.
- **Bug real que destapó MO-IN-01:** 13 StateNotifier asignaban el estado después de desecharse, por ejemplo al cerrar sesión con una carga en curso. Arreglado en **#335**, con prueba.
