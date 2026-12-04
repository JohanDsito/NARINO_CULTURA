import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:narino_cultura/core/theme/app_theme.dart';

/// Monta [home] con tema real, tamaño de teléfono y un router donde las rutas
/// a las que navega la tienda muestran un texto `ruta:<ubicación>`.
/// Con [pushed] la pantalla se abre encima de `inicio` (para probar "volver").
Future<void> mktPumpApp(
  WidgetTester tester,
  Widget home, {
  List<Override> overrides = const [],
  bool dark = false,
  double width = 430,
  double height = 1400,
  bool pushed = false,
}) async {
  tester.view.physicalSize = Size(width * 3, height * 3);
  tester.view.devicePixelRatio = 3;
  addTearDown(tester.view.reset);

  Widget stub(GoRouterState s) =>
      Scaffold(body: Center(child: Text('ruta:${s.uri}')));
  final router = GoRouter(
    routes: [
      GoRoute(
          path: '/',
          builder: (_, __) =>
              pushed ? const Scaffold(body: Text('inicio')) : home),
      GoRoute(path: '/aqui', builder: (_, __) => home),
      for (final p in [
        '/marketplace',
        '/marketplace/cart',
        '/marketplace/favorites',
        '/marketplace/purchases',
        '/marketplace/sales',
        '/marketplace/order/:id',
        '/marketplace/checkout',
        '/marketplace/entrega',
        '/marketplace/payment-result',
        '/artworks/publish',
        '/artworks/:id',
        '/catalog',
      ])
        GoRoute(path: p, builder: (_, s) => stub(s)),
    ],
  );
  addTearDown(router.dispose);

  await tester.pumpWidget(
    ProviderScope(
      overrides: overrides,
      child: MaterialApp.router(
        theme: dark ? AppTheme.dark : AppTheme.light,
        routerConfig: router,
      ),
    ),
  );
  if (pushed) router.push('/aqui');
  await mktSettle(tester);
}

/// Deja correr microtareas y animaciones cortas sin `pumpAndSettle`.
Future<void> mktSettle(WidgetTester tester) async {
  for (var i = 0; i < 4; i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
}
