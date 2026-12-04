import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:narino_cultura/core/router/secciones.dart';
import 'package:narino_cultura/core/theme/app_theme.dart';
import 'package:narino_cultura/shared/widgets/design/design.dart';

/// V-0033: las pestañas internas de una sección. Se construyen con la ruta de cada pantalla, que se conoce al correr
/// (no como constante): así el constructor se ejecuta y se mide en la cobertura de la suite completa.
void main() {
  Future<GoRouter> abrir(WidgetTester tester, String inicio) async {
    Widget pantalla(String ruta) => Scaffold(
          body: Column(children: [
            NcPestanasSeccion(pestanas: kPestanasTienda, actual: ruta),
            Text('pantalla $ruta'),
          ]),
        );
    final router = GoRouter(initialLocation: inicio, routes: [
      for (final (_, ruta) in kPestanasTienda) GoRoute(path: ruta, builder: (_, s) => pantalla(s.uri.path)),
    ]);
    await tester.pumpWidget(MaterialApp.router(theme: AppTheme.light, routerConfig: router));
    await tester.pumpAndSettle();
    return router;
  }

  testWidgets('marca la pestaña de la ruta abierta y lleva a la otra sin apilar', (tester) async {
    final router = await abrir(tester, '/marketplace');
    expect(DefaultTabController.of(tester.element(find.byType(TabBar))).index, 0);

    await tester.tap(find.text('Subastas'));
    await tester.pumpAndSettle();
    expect(find.text('pantalla /auctions'), findsOneWidget);
    expect(DefaultTabController.of(tester.element(find.byType(TabBar))).index, 1);
    expect(router.canPop(), isFalse);

    // Tocar la pestaña abierta no navega
    await tester.tap(find.text('Subastas'));
    await tester.pumpAndSettle();
    expect(find.text('pantalla /auctions'), findsOneWidget);
  });
}
