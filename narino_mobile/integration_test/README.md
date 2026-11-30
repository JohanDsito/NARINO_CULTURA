# Pruebas de integración (móvil)

Archivos: `integration_test.dart` (MO-IN-01..16) y `performance_test.dart` (MO-PE-01..05). El soporte está en
`support/`, una clase por archivo.

## Regla de seguridad

Nunca corren contra producción. Al inicio de `main()` el guard `support/entorno_pruebas.dart`
exige `--dart-define=API_BASE_URL=...` y aborta si esa URL (o el WebSocket de subastas) contiene
`railway.app` o `narinocultura`. MO-IN-03 (registro, crea un usuario real) solo corre si el host es
local: `localhost`, loopback (127.x, ::1) o IP privada (10.x —incluye 10.0.2.2 del emulador—,
172.16–31.x, 192.168.x); si no, se omite (`skip`).

## Cómo están hechas

- **Un solo arranque.** `prepararArranque()` corre una vez en `setUpAll`. Cada prueba monta
  `NarinoCulturaApp` con `tester.pumpWidget` dentro de un `ProviderScope` nuevo (`AppDePrueba.abrir`), así el
  router y el estado empiezan limpios. No se llama a `main()`: `ApiClient` no admite inicializarse dos veces.
- **Esperas con tope.** `Espera.hasta` bombea de a 100 ms hasta que aparece lo que importa (una pantalla, un
  texto) y falla con un mensaje claro a los 20 s. No se usa `pumpAndSettle`, que nunca se asienta con las
  animaciones continuas (brillo de los esqueletos, «escribiendo», «en vivo»).
- **Cada caso comprueba lo que dice.** Las pantallas se buscan por tipo (`HomeScreen`, `CatalogScreen`…), los
  textos son los de la UI actual, y los efectos se confirman también en el backend (favorito, carrito).
  Antes de cada prueba con sesión, el carrito y los favoritos quedan vacíos (`ApiDePrueba`).
- **Datos esperados.** Los de `seed_demo` (`support/datos_demo.dart`): las obras «… E2E», la categoría
  Pintura, la subasta activa y el evento. Si cambian en el backend, se cambian ahí.

## 1. Levantar el backend local

Con Postgres local y los datos de demostración:

```
cd Backend/narinocultura_backend
export DJANGO_SETTINGS_MODULE=config.settings.e2e
export DATABASE_URL=postgres://<usuario>:<clave>@127.0.0.1:<puerto>/<base>
python manage.py migrate
python manage.py seed_demo --confirmar      # comprador@demo.test / Demo1234!
python -m daphne -b 0.0.0.0 -p 8000 config.asgi:application
```

`seed_demo` se niega a correr fuera de `e2e` o `development` y contra la base de Railway.

## 2. Correr en un celular real o emulador

Con el celular por USB, `adb reverse` hace que `127.0.0.1:8000` del celular llegue al PC (en el emulador
Android se puede usar `http://10.0.2.2:8000` sin `adb reverse`):

```
adb reverse tcp:8000 tcp:8000
cd narino_mobile
flutter devices
flutter test integration_test/integration_test.dart -d <id-del-dispositivo> \
  --dart-define=API_BASE_URL=http://127.0.0.1:8000 \
  --dart-define=TEST_EMAIL=comprador@demo.test --dart-define=TEST_PASSWORD=Demo1234!
```

Rendimiento, en modo profile. `flutter test` no admite `--profile`, así que se usa `flutter drive` con el driver
de `test_driver/`:

```
flutter drive --driver=test_driver/perf_driver.dart --target=integration_test/performance_test.dart \
  -d <id-del-dispositivo> --profile \
  --dart-define=API_BASE_URL=http://127.0.0.1:8000 \
  --dart-define=TEST_EMAIL=comprador@demo.test --dart-define=TEST_PASSWORD=Demo1234!
```

- MO-PE-01 mide desde que se monta la app hasta ver el inicio con sesión (`prepararArranque()` queda fuera).
- MO-PE-03 mide la carga del catálogo hasta la primera obra: las obras de `seed_demo` no traen imagen.
- Las trazas de MO-PE-02, 04 y 05 quedan en `build/<clave>.timeline_summary.json`: frames, tiempos de build y de
  raster, y frames perdidos (más de 16 ms).

## 3. Guardar evidencia

```
mkdir -p evidencias
flutter test integration_test/integration_test.dart -d <id-del-dispositivo> --reporter expanded \
  --dart-define=API_BASE_URL=http://127.0.0.1:8000 \
  --dart-define=TEST_EMAIL=comprador@demo.test --dart-define=TEST_PASSWORD=Demo1234! \
  2>&1 | tee evidencias/integration_AAAA-MM-DD.txt
```

Revisa el archivo antes de compartirlo: no debe tener credenciales reales ni rutas locales.

## Pendiente

Ejecutarlas en un emulador dentro de CI queda como trabajo futuro.
