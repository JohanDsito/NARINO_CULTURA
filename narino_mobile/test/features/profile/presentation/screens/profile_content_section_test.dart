import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:narino_cultura/core/theme/app_theme.dart';
import 'package:narino_cultura/features/profile/presentation/screens/my_profile_screen/profile_content_section.dart';

import '../../../../support/covb_app.dart';

void main() {
  Future<void> abrir(WidgetTester tester) async {
    tester.view.physicalSize = const Size(360, 1800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(covbApp(
      const Scaffold(
        body: SingleChildScrollView(
          child: ProfileContentSection(profile: null, esMusico: false),
        ),
      ),
      theme: AppTheme.light,
    ));
  }

  testWidgets('ofrece mis obras y mis ventas, sin portafolio ni "Pronto"',
      (tester) async {
    await abrir(tester);

    expect(find.text('Mis obras'), findsOneWidget);
    expect(find.text('Mis ventas'), findsOneWidget);
    expect(find.text('Mi portafolio'), findsNothing);
    expect(find.text('Pronto'), findsNothing);
  });

  testWidgets('Mis ventas lleva al historial de ventas', (tester) async {
    await abrir(tester);

    await tester.tap(find.text('Mis ventas'));
    await tester.pumpAndSettle();

    expect(find.text('ruta: /marketplace/sales'), findsOneWidget);
  });

  for (final (titulo, ruta) in [
    ('Mis pagos', '/profile/payouts'),
    ('Datos de pago', '/profile/payout-account'),
    ('Envíos', '/profile/shipping'),
  ]) {
    testWidgets('«$titulo» lleva a su pantalla', (tester) async {
      await abrir(tester);
      await tester.tap(find.text(titulo));
      await tester.pumpAndSettle();
      expect(find.text('ruta: $ruta'), findsOneWidget);
    });
  }
}
