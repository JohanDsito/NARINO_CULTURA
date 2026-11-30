// PRUEBAS DE RENDIMIENTO MO-PE-01 a MO-PE-05
// Backend: SOLO local (nunca producción), con `seed_demo`. Ver integration_test/README.md.
//
//   flutter drive --driver=test_driver/perf_driver.dart \
//     --target=integration_test/performance_test.dart -d <dispositivo> --profile \
//     --dart-define=API_BASE_URL=http://127.0.0.1:8000 \
//     --dart-define=TEST_EMAIL=comprador@demo.test \
//     --dart-define=TEST_PASSWORD=Demo1234!
//
// --profile mide el rendimiento real (sin el modo debug); `flutter test` no lo
// admite, por eso se usa `flutter drive`. El driver guarda en build/ el resumen
// de cada traza (`<clave>.timeline_summary.json`). Durante la corrida se puede
// abrir DevTools (Performance y Memory) con la URL que imprime la consola.

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';

import 'package:narino_cultura/bootstrap.dart';
import 'package:narino_cultura/features/artworks/presentation/screens/catalog_screen.dart';
import 'package:narino_cultura/features/artworks/presentation/screens/catalog_screen/artwork_card.dart';
import 'package:narino_cultura/features/auctions/presentation/screens/auctions_screen.dart';
import 'package:narino_cultura/features/events/presentation/screens/events_screen.dart';
import 'package:narino_cultura/features/home/presentation/screens/home_screen.dart';
import 'package:narino_cultura/features/marketplace/presentation/screens/marketplace_screen.dart';
import 'package:narino_cultura/features/profile/presentation/screens/my_profile_screen.dart';
import 'package:narino_cultura/shared/widgets/design/design.dart';

import 'support/api_de_prueba.dart';
import 'support/app_de_prueba.dart';
import 'support/entorno_pruebas.dart';
import 'support/espera.dart';

const _email = String.fromEnvironment('TEST_EMAIL', defaultValue: '');
const _password = String.fromEnvironment('TEST_PASSWORD', defaultValue: '');

// ─── Umbrales ────────────────────────────────────────────────────────────────

const _maxArranqueMs = 4000; // de montar la app a ver el inicio
const _maxTransicionMs = 600; // por pestaña
const _maxCatalogoMs = 6000; // catálogo con sus obras

/// Pestañas de la barra inferior y la pantalla que abre cada una.
final _pestanas = <String, Finder>{
  'Catálogo': find.byType(CatalogScreen),
  'Tienda': find.byType(MarketplaceScreen),
  'Subastas': find.byType(AuctionsScreen),
  'Eventos': find.byType(EventsScreen),
  'Perfil': find.byType(MyProfileScreen),
  'Inicio': find.byType(HomeScreen),
};

final _inicio = find.byType(HomeScreen);

/// El área desplazable del catálogo.
Finder _desplazableDelCatalogo() => find
    .descendant(of: find.byType(CatalogScreen), matching: find.byType(Scrollable))
    .first;

String _veredicto(int ms, int umbral) =>
    ms <= umbral ? '✅ dentro del umbral' : '⚠️ supera el umbral';

void main() {
  EntornoPruebas.exigirEntornoSeguro();
  final binding = IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() async {
    await prepararArranque();
    await ApiDePrueba.iniciarSesion(_email, _password);
  });

  // MO-PE-01: de montar la app a ver el inicio (con sesión guardada).
  // prepararArranque() corre una vez en setUpAll y no entra en la medición.
  testWidgets('MO-PE-01: Tiempo de arranque de la app', (tester) async {
    final sw = Stopwatch()..start();
    await AppDePrueba.abrir(tester, _inicio);
    sw.stop();

    final ms = sw.elapsedMilliseconds;
    debugPrint('⏱ MO-PE-01 arranque: $ms ms → ${_veredicto(ms, _maxArranqueMs)}');
    expect(ms, lessThanOrEqualTo(_maxArranqueMs));
  });

  // MO-PE-02: fluidez al desplazar el catálogo. La traza queda en el reporte
  // con la clave mo_pe_02_catalog_scroll (frames de más de 16 ms = tirones).
  testWidgets('MO-PE-02: Fluidez de scroll en el catálogo (60 fps)',
      (tester) async {
    await AppDePrueba.abrir(tester, _inicio);
    await AppDePrueba.irA(tester, 'Catálogo', _pestanas['Catálogo']!);
    await Espera.hasta(tester, find.byType(CatalogArtworkCard));

    await binding.traceAction(
      () async {
        for (var i = 0; i < 3; i++) {
          await tester.fling(
              _desplazableDelCatalogo(), const Offset(0, -600), 3000);
          await Espera.durante(tester, const Duration(milliseconds: 700));
          await tester.fling(
              _desplazableDelCatalogo(), const Offset(0, 600), 3000);
          await Espera.durante(tester, const Duration(milliseconds: 700));
        }
      },
      reportKey: 'mo_pe_02_catalog_scroll',
    );

    // Sigue en el catálogo y con sus obras después de desplazarse
    expect(_pestanas['Catálogo']!, findsOneWidget);
    expect(find.byType(CatalogArtworkCard), findsWidgets);
    debugPrint('✅ MO-PE-02: traza capturada (mo_pe_02_catalog_scroll)');
  });

  // MO-PE-03: del toque en la pestaña a ver la primera obra del catálogo
  // (petición a la API y dibujo de las tarjetas). Las obras de seed_demo no
  // traen imagen: se mide la carga del contenido, no de fotos remotas.
  testWidgets('MO-PE-03: Tiempo de carga del catálogo', (tester) async {
    await AppDePrueba.abrir(tester, _inicio);

    final sw = Stopwatch()..start();
    await AppDePrueba.irA(tester, 'Catálogo', _pestanas['Catálogo']!);
    await Espera.hasta(tester, find.byType(CatalogArtworkCard),
        tope: const Duration(milliseconds: _maxCatalogoMs * 2));
    sw.stop();

    final ms = sw.elapsedMilliseconds;
    debugPrint('⏱ MO-PE-03 catálogo: $ms ms → ${_veredicto(ms, _maxCatalogoMs)}');
    expect(ms, lessThanOrEqualTo(_maxCatalogoMs));
  });

  // MO-PE-04: transición a cada pestaña, hasta que su pantalla está montada.
  testWidgets('MO-PE-04: Velocidad de transición entre pantallas',
      (tester) async {
    await AppDePrueba.abrir(tester, _inicio);
    final tiempos = <String, int>{};

    await binding.traceAction(
      () async {
        for (final MapEntry(key: pestana, value: pantalla) in _pestanas.entries) {
          final sw = Stopwatch()..start();
          await AppDePrueba.irA(tester, pestana, pantalla);
          sw.stop();
          tiempos[pestana] = sw.elapsedMilliseconds;
        }
      },
      reportKey: 'mo_pe_04_navigation',
    );

    for (final MapEntry(key: pestana, value: ms) in tiempos.entries) {
      debugPrint('⏱ MO-PE-04 ${pestana.padRight(9)} $ms ms → '
          '${_veredicto(ms, _maxTransicionMs)}');
    }
    // El mismo criterio de la versión anterior del plan: cada transición se
    // informa contra 600 ms y la prueba falla si alguna pasa de 3 veces eso
    final maximo = tiempos.values.reduce((a, b) => a > b ? a : b);
    expect(maximo, lessThanOrEqualTo(_maxTransicionMs * 3),
        reason: 'Alguna pestaña tardó más de ${_maxTransicionMs * 3} ms: $tiempos');
  });

  // MO-PE-05: recorrer todos los módulos dos veces y desplazar el catálogo.
  // La memoria se compara en DevTools > Memory (snapshot antes y después); la
  // prueba comprueba que la app sigue respondiendo en cada pantalla.
  testWidgets('MO-PE-05: Uso de memoria durante la sesión completa',
      (tester) async {
    await AppDePrueba.abrir(tester, _inicio);

    await binding.traceAction(
      () async {
        for (var vuelta = 0; vuelta < 2; vuelta++) {
          for (final MapEntry(key: pestana, value: pantalla)
              in _pestanas.entries) {
            await AppDePrueba.irA(tester, pestana, pantalla);
          }
        }
        await AppDePrueba.irA(tester, 'Catálogo', _pestanas['Catálogo']!);
        await Espera.hasta(tester, find.byType(CatalogArtworkCard));
        await tester.fling(
            _desplazableDelCatalogo(), const Offset(0, -800), 2000);
        await Espera.durante(tester, const Duration(seconds: 1));
        await tester.fling(_desplazableDelCatalogo(), const Offset(0, 800), 2000);
        await Espera.durante(tester, const Duration(seconds: 1));
      },
      reportKey: 'mo_pe_05_memory_session',
    );

    expect(find.byType(NcTabBar), findsOneWidget,
        reason: 'La app debe seguir respondiendo tras recorrer todos los módulos');
    debugPrint('✅ MO-PE-05: recorrido completo; revisa DevTools > Memory');
  });
}
