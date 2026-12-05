import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:narino_cultura/core/theme/app_theme.dart';

/// Monta [home] en `/` con tema real, tamaño de teléfono y un router donde las
/// rutas a las que navegan las pantallas de subastas muestran un texto
/// `ruta:<ubicación>`. Con [pushed] la pantalla se abre encima de `inicio`
/// (para poder probar el "volver"). Tras navegar, el test comprueba el texto `ruta:/...`.
Future<void> aucPumpApp(
  WidgetTester tester,
  Widget home, {
  List<Override> overrides = const [],
  bool dark = false,
  double width = 390,
  double height = 844,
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
      GoRoute(path: '/auctions', builder: (_, s) => stub(s)),
      GoRoute(path: '/auctions/history', builder: (_, s) => stub(s)),
      GoRoute(path: '/auctions/:id/edit', builder: (_, s) => stub(s)),
      GoRoute(path: '/auctions/new', builder: (_, s) => stub(s)),
      GoRoute(path: '/auctions/:id', builder: (_, s) => stub(s)),
      GoRoute(path: '/artworks/:id', builder: (_, s) => stub(s)),
      GoRoute(path: '/marketplace/checkout', builder: (_, s) => stub(s)),
      // V-0037: a dónde lleva «Completa tus datos para vender»
      GoRoute(path: '/profile/payout-account', builder: (_, s) => stub(s)),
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
  if (pushed) {
    router.push('/aqui');
  }
  await aucSettle(tester);
}

/// Deja correr microtareas y animaciones cortas. No usa `pumpAndSettle`
/// porque la cuenta regresiva y el punto "en vivo" nunca terminan.
Future<void> aucSettle(WidgetTester tester) async {
  for (var i = 0; i < 4; i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
}
