import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:narino_cultura/core/router/app_router.dart';
import 'package:narino_cultura/core/router/rutas_abiertas.dart';
import 'package:narino_cultura/features/legal/data/legal_service.dart';
import 'package:narino_cultura/features/legal/presentation/providers/legal_providers.dart';

void main() {
  test('el servicio por defecto es el de la API', () {
    final contenedor = ProviderContainer();
    addTearDown(contenedor.dispose);
    expect(contenedor.read(legalServiceProvider), isA<LegalService>());
    expect(contenedor.read(aplazamientoLegalProvider), isFalse);
  });

  testWidgets('abre «Actualizamos los términos y la política» una sola vez aunque se pida dos', (tester) async {
    final router = GoRouter(initialLocation: '/', routes: [
      GoRoute(path: '/', builder: (_, __) => const Text('INICIO')),
      GoRoute(path: kRutaAceptacionLegal, builder: (_, __) => const Text('ACEPTAR')),
    ]);
    addTearDown(router.dispose);
    final contenedor = ProviderContainer(overrides: [appRouterProvider.overrideWithValue(router)]);
    addTearDown(contenedor.dispose);
    await tester.pumpWidget(MaterialApp.router(routerConfig: router));
    contenedor.read(abrirAceptacionLegalProvider)();
    await tester.pumpAndSettle();
    contenedor.read(abrirAceptacionLegalProvider)();
    await tester.pumpAndSettle();
    expect(find.text('ACEPTAR'), findsOneWidget);
    router.pop();
    await tester.pumpAndSettle();
    expect(find.text('INICIO'), findsOneWidget);
  });
}
