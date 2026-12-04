import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:narino_cultura/core/theme/app_theme.dart';

/// Monta [home] en `/` dentro de un GoRouter de prueba. Cada patrón de
/// [destinos] (p. ej. `/events/:id`) abre una pantalla que muestra
/// `DESTINO <ubicación>` y recibe el `extra` como `EXTRA <valor>`, para
/// comprobar a dónde navega la pantalla probada.
Widget cobdApp(
  Widget home, {
  List<Override> overrides = const [],
  List<String> destinos = const [],
  List<GoRoute> rutas = const [],
  ThemeData? tema,
}) {
  final router = GoRouter(
    initialLocation: '/',
    routes: [
      GoRoute(path: '/', builder: (_, __) => home),
      ...rutas,
      for (final d in destinos)
        GoRoute(
          path: d,
          builder: (_, s) => Scaffold(
            body: Column(children: [
              Text('DESTINO ${s.uri}'),
              if (s.extra != null) Text('EXTRA ${s.extra}'),
            ]),
          ),
        ),
    ],
  );
  return ProviderScope(
    overrides: overrides,
    child: MaterialApp.router(
      theme: tema ?? AppTheme.light,
      routerConfig: router,
    ),
  );
}

/// Tamaño de pantalla fijo para widget tests (por defecto 390x1400).
void cobdPantalla(WidgetTester tester, {double ancho = 390, double alto = 1400}) {
  tester.view.physicalSize = Size(ancho, alto);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
}

/// Avanza el reloj en pasos cortos. Sirve donde `pumpAndSettle` nunca termina
/// porque hay una animación infinita (por ejemplo, el brillo de los esqueletos
/// de carga).
Future<void> cobdAsentar(WidgetTester tester, {int pasos = 8}) async {
  for (var i = 0; i < pasos; i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
}
