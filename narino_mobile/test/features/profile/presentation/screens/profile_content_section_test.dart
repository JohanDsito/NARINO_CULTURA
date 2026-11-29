import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:narino_cultura/core/theme/app_theme.dart';
import 'package:narino_cultura/features/profile/presentation/screens/my_profile_screen/profile_content_section.dart';

import '../../../../support/covb_app.dart';

void main() {
  Future<void> abrir(WidgetTester tester, {Set<String>? proximas}) async {
    tester.view.physicalSize = const Size(360, 1800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(covbApp(
      Scaffold(
        body: SingleChildScrollView(
          child: proximas == null
              ? const ProfileContentSection(profile: null, esMusico: false)
              : ProfileContentSection(
                  profile: null, esMusico: false, funcionesProximas: proximas),
        ),
      ),
      theme: AppTheme.light,
    ));
  }

  testWidgets('con el portafolio ya disponible lleva a Mi portafolio',
      (tester) async {
    await abrir(tester, proximas: const {});

    expect(find.text('Pronto'), findsNothing);
    await tester.tap(find.text('Mi portafolio'));
    await tester.pumpAndSettle();

    expect(find.text('ruta: /profile/portfolio'), findsOneWidget);
  });

  testWidgets('mientras el servidor no lo tiene, avisa que viene pronto',
      (tester) async {
    await abrir(tester);

    expect(find.text('Pronto'), findsOneWidget);
    await tester.tap(find.text('Mi portafolio'));
    await tester.pump();

    expect(find.textContaining('El portafolio estará disponible muy pronto'),
        findsOneWidget);
    expect(find.textContaining('ruta:'), findsNothing);
  });
}
