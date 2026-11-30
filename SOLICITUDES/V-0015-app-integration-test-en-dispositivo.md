---
id: V-0015
tipo: reportar-bug
estado: en-curso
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
