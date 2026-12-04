import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:narino_cultura/core/router/rutas_abiertas.dart';
import 'package:narino_cultura/core/theme/app_theme.dart';
import 'package:narino_cultura/core/theme/nc_theme.dart';
import 'package:narino_cultura/features/legal/presentation/widgets/casilla_legal.dart';

import '../../../../support/covb_app.dart';
import '../../../../support/pantalla_movil.dart';

const _privacidad = 'Autorizo el tratamiento de mis datos según la Política de privacidad';
const _terminos = 'Acepto los Términos y condiciones';

void main() {
  Future<List<bool>> montar(WidgetTester tester, {bool accepted = false, bool enabled = true}) async {
    pantallaMovil(tester);
    final cambios = <bool>[];
    await tester.pumpWidget(covbApp(
      Scaffold(
        body: CasillaLegal.privacidad(accepted: accepted, enabled: enabled, onChanged: cambios.add),
      ),
      theme: AppTheme.light,
    ));
    return cambios;
  }

  /// Las dos casillas, con cada documento en su ruta.
  Future<List<String>> montarConRutas(WidgetTester tester) async {
    pantallaMovil(tester);
    final cambios = <String>[];
    final router = GoRouter(routes: [
      GoRoute(
        path: '/',
        builder: (_, __) => Scaffold(
          body: Column(children: [
            CasillaLegal.privacidad(accepted: false, onChanged: (v) => cambios.add('privacidad $v')),
            CasillaLegal.terminos(accepted: false, onChanged: (v) => cambios.add('terminos $v')),
          ]),
        ),
      ),
      GoRoute(path: kRutaPoliticaPrivacidad, builder: (_, __) => const Scaffold(body: Text('POLITICA ABIERTA'))),
      GoRoute(path: kRutaTerminos, builder: (_, __) => const Scaffold(body: Text('TERMINOS ABIERTOS'))),
    ]);
    addTearDown(router.dispose);
    await tester.pumpWidget(MaterialApp.router(theme: AppTheme.light, routerConfig: router));
    return cambios;
  }

  testWidgets('al tocarlo avisa el valor contrario', (tester) async {
    final cambios = await montar(tester, accepted: false);
    await tester.tap(find.byType(CasillaLegal));
    await tester.pump();
    expect(cambios, [true]);
  });

  testWidgets('dice cada documento con su frase', (tester) async {
    await montarConRutas(tester);
    expect(find.text('$_privacidad.', findRichText: true), findsOneWidget);
    expect(find.text('$_terminos.', findRichText: true), findsOneWidget);
  });

  testWidgets('con el lector de pantalla también se marca', (tester) async {
    final semantica = tester.ensureSemantics();
    final cambios = await montar(tester, accepted: true);

    tester.semantics.tap(find.semantics.byLabel(_privacidad));
    await tester.pump();

    expect(cambios, [false]);
    semantica.dispose();
  });

  testWidgets('«Política de privacidad» abre la política sin marcar la casilla', (tester) async {
    final cambios = await montarConRutas(tester);
    await tester.tapOnText(find.textRange.ofSubstring('Política de privacidad'));
    await tester.pumpAndSettle();
    expect(find.text('POLITICA ABIERTA'), findsOneWidget);
    expect(cambios, isEmpty);
  });

  testWidgets('«Términos y condiciones» abre los términos sin marcar la casilla', (tester) async {
    final cambios = await montarConRutas(tester);
    await tester.tapOnText(find.textRange.ofSubstring('Términos y condiciones'));
    await tester.pumpAndSettle();
    expect(find.text('TERMINOS ABIERTOS'), findsOneWidget);
    expect(cambios, isEmpty);
  });

  testWidgets('con el lector de pantalla el enlace es un nodo aparte y se activa', (tester) async {
    final semantica = tester.ensureSemantics();
    final cambios = await montarConRutas(tester);

    final enlace = find.semantics.byLabel('Términos y condiciones');
    expect(enlace, findsOneWidget);
    expect(enlace.evaluate().single.getSemanticsData().hasAction(SemanticsAction.tap), isTrue);
    // La casilla sigue siendo otro nodo, con su propia etiqueta
    expect(find.semantics.byLabel(_terminos), findsOneWidget);

    tester.semantics.tap(enlace);
    await tester.pumpAndSettle();

    expect(find.text('TERMINOS ABIERTOS'), findsOneWidget);
    expect(cambios, isEmpty);
    semantica.dispose();
  });

  testWidgets('deshabilitado no responde', (tester) async {
    final cambios = await montar(tester, enabled: false);
    await tester.tap(find.byType(CasillaLegal));
    await tester.pump();
    expect(cambios, isEmpty);
  });

  testWidgets('la casilla interna no cambia por sí sola', (tester) async {
    final cambios = await montar(tester);
    final casilla = tester.widget<Checkbox>(find.byType(Checkbox));
    casilla.onChanged!(true);
    expect(cambios, isEmpty);
  });

  testWidgets('con error se marca el borde en tomate', (tester) async {
    pantallaMovil(tester);
    await tester.pumpWidget(covbApp(
      Scaffold(body: CasillaLegal.terminos(accepted: false, showError: true, onChanged: (_) {})),
      theme: AppTheme.light,
    ));
    final caja = tester.widget<AnimatedContainer>(find.byType(AnimatedContainer));
    final borde = (caja.decoration! as BoxDecoration).border! as Border;
    expect(borde.top.color, AppTheme.light.extension<NcColors>()!.tomateA.fill);
  });
}
