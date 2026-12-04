import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:narino_cultura/core/router/rutas_abiertas.dart';
import 'package:narino_cultura/core/theme/app_theme.dart';
import 'package:narino_cultura/features/auth/presentation/widgets/auth_fields/terms_check.dart';

import '../../../../support/covb_app.dart';
import '../../../../support/pantalla_movil.dart';

void main() {
  Future<List<bool>> montar(WidgetTester tester,
      {bool accepted = false, bool enabled = true}) async {
    pantallaMovil(tester);
    final cambios = <bool>[];
    await tester.pumpWidget(covbApp(
      Scaffold(
        body: TermsCheck(
          accepted: accepted,
          enabled: enabled,
          onChanged: cambios.add,
        ),
      ),
      theme: AppTheme.light,
    ));
    return cambios;
  }

  testWidgets('al tocarlo avisa el valor contrario', (tester) async {
    final cambios = await montar(tester, accepted: false);
    await tester.tap(find.byType(TermsCheck));
    await tester.pump();
    expect(cambios, [true]);
  });

  testWidgets('con el lector de pantalla también se marca', (tester) async {
    final semantica = tester.ensureSemantics();
    final cambios = await montar(tester, accepted: true);

    tester.semantics.tap(find.semantics.byLabel(
        'Acepto los Términos y Condiciones y la Política de Privacidad'));
    await tester.pump();

    expect(cambios, [false]);
    semantica.dispose();
  });

  testWidgets('"Política de Privacidad" abre la política sin marcar la casilla',
      (tester) async {
    pantallaMovil(tester);
    final cambios = <bool>[];
    final router = GoRouter(routes: [
      GoRoute(
        path: '/',
        builder: (_, __) => Scaffold(
          body: TermsCheck(accepted: false, onChanged: cambios.add),
        ),
      ),
      GoRoute(
        path: kRutaPoliticaPrivacidad,
        builder: (_, __) => const Scaffold(body: Text('POLITICA ABIERTA')),
      ),
    ]);
    addTearDown(router.dispose);
    await tester.pumpWidget(
        MaterialApp.router(theme: AppTheme.light, routerConfig: router));

    await tester
        .tapOnText(find.textRange.ofSubstring('Política de Privacidad'));
    await tester.pumpAndSettle();

    expect(find.text('POLITICA ABIERTA'), findsOneWidget);
    expect(cambios, isEmpty);
  });

  testWidgets(
      'con el lector de pantalla el enlace es un nodo aparte y se activa',
      (tester) async {
    final semantica = tester.ensureSemantics();
    pantallaMovil(tester);
    final cambios = <bool>[];
    final router = GoRouter(routes: [
      GoRoute(
        path: '/',
        builder: (_, __) => Scaffold(
          body: TermsCheck(accepted: false, onChanged: cambios.add),
        ),
      ),
      GoRoute(
        path: kRutaPoliticaPrivacidad,
        builder: (_, __) => const Scaffold(body: Text('POLITICA ABIERTA')),
      ),
    ]);
    addTearDown(router.dispose);
    await tester.pumpWidget(
        MaterialApp.router(theme: AppTheme.light, routerConfig: router));

    final enlace = find.semantics.byLabel('Política de Privacidad');
    expect(enlace, findsOneWidget);
    expect(
        enlace
            .evaluate()
            .single
            .getSemanticsData()
            .hasAction(SemanticsAction.tap),
        isTrue);
    // La casilla sigue siendo otro nodo, con su propia etiqueta
    expect(
        find.semantics.byLabel(
            'Acepto los Términos y Condiciones y la Política de Privacidad'),
        findsOneWidget);

    tester.semantics.tap(enlace);
    await tester.pumpAndSettle();

    expect(find.text('POLITICA ABIERTA'), findsOneWidget);
    expect(cambios, isEmpty);
    semantica.dispose();
  });

  testWidgets('deshabilitado no responde', (tester) async {
    final cambios = await montar(tester, enabled: false);
    await tester.tap(find.byType(TermsCheck));
    await tester.pump();
    expect(cambios, isEmpty);
  });

  testWidgets('la casilla interna no cambia por sí sola', (tester) async {
    final cambios = await montar(tester);
    final casilla = tester.widget<Checkbox>(find.byType(Checkbox));
    casilla.onChanged!(true);
    expect(cambios, isEmpty);
  });
}
