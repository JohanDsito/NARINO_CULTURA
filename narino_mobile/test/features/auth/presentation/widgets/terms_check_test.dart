import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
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
