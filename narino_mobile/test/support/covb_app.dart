// App de prueba con GoRouter: la pantalla bajo prueba en '/' y cualquier otra
// ruta muestra un texto 'ruta: <uri>' para comprobar la navegación.
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

GoRouter covbRouter(Widget home, {String inicial = '/'}) {
  Widget destino(GoRouterState s) =>
      Scaffold(body: Center(child: Text('ruta: ${s.uri}')));
  return GoRouter(
    initialLocation: inicial,
    routes: [
      GoRoute(path: '/', builder: (_, __) => home),
      GoRoute(path: '/:a', builder: (_, s) => destino(s)),
      GoRoute(path: '/:a/:b', builder: (_, s) => destino(s)),
      GoRoute(path: '/:a/:b/:c', builder: (_, s) => destino(s)),
    ],
  );
}

/// ProviderScope + MaterialApp.router con [home] en '/'.
Widget covbApp(
  Widget home, {
  List<Override> overrides = const [],
  GoRouter? router,
  ThemeData? theme,
}) {
  return ProviderScope(
    overrides: overrides,
    child: MaterialApp.router(
      theme: theme,
      routerConfig: router ?? covbRouter(home),
    ),
  );
}

/// Router con una pantalla de inicio y [pantalla] en '/pantalla': el test
/// hace `router.push('/pantalla')` para poder probar `pop`.
GoRouter covbRouterApilado(Widget pantalla) {
  Widget destino(GoRouterState s) =>
      Scaffold(body: Center(child: Text('ruta: ${s.uri}')));
  return GoRouter(
    routes: [
      GoRoute(
          path: '/',
          builder: (_, __) => const Scaffold(body: Text('inicio'))),
      GoRoute(path: '/pantalla', builder: (_, __) => pantalla),
      GoRoute(path: '/:a', builder: (_, s) => destino(s)),
      GoRoute(path: '/:a/:b', builder: (_, s) => destino(s)),
      GoRoute(path: '/:a/:b/:c', builder: (_, s) => destino(s)),
    ],
  );
}
