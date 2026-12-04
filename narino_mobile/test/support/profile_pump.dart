import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';

/// Monta [home] en `/` dentro de un [GoRouter] de prueba. Cualquier otra ruta
/// muestra `RUTA <ubicación>` (así se verifica a dónde navega la pantalla).
/// Devuelve el router para inspeccionarlo.
Future<GoRouter> pumpProfileRouted(
  WidgetTester tester,
  Widget home, {
  List<Override> overrides = const [],
  String initialLocation = '/',
  List<RouteBase> extraRoutes = const [],
  Size size = const Size(800, 1800),
  ThemeData? theme,
}) async {
  // Pantalla alta: las listas perezosas construyen todo su contenido.
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final router = GoRouter(
    initialLocation: initialLocation,
    routes: [
      GoRoute(path: '/', builder: (_, __) => home),
      ...extraRoutes,
    ],
    errorBuilder: (_, state) => Scaffold(
      appBar: AppBar(),
      body: Text('RUTA ${state.uri}'),
    ),
  );
  addTearDown(router.dispose);
  await tester.pumpWidget(
    ProviderScope(
      overrides: overrides,
      child: MaterialApp.router(
        theme: theme,
        routerConfig: router,
        // Sin animaciones: las animaciones infinitas (el brillo de los
        // esqueletos de carga) impedirían que pumpAndSettle termine.
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context).copyWith(disableAnimations: true),
          child: child!,
        ),
      ),
    ),
  );
  await tester.pump();
  return router;
}

/// Monta una pantalla "encima" de un inicio (`INICIO`) con un push, de modo
/// que `context.pop()` tenga a dónde volver. Devuelve el router.
Future<GoRouter> pumpProfilePushed(
  WidgetTester tester,
  Widget screen, {
  List<Override> overrides = const [],

  /// `false` cuando la pantalla tiene animaciones infinitas (indicadores de
  /// carga) y `pumpAndSettle` no terminaría.
  bool settle = true,
}) async {
  final router = await pumpProfileRouted(
    tester,
    const Scaffold(body: Text('INICIO')),
    overrides: overrides,
    extraRoutes: [GoRoute(path: '/pantalla', builder: (_, __) => screen)],
  );
  router.push('/pantalla');
  if (settle) {
    await tester.pumpAndSettle();
  } else {
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
  }
  return router;
}
