import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:narino_cultura/core/theme/app_theme.dart';
import 'package:narino_cultura/shared/widgets/design/design.dart';

import '../../../support/covb_app.dart';

void main() {
  testWidgets('mientras carga, tocarlo no dispara la acción', (tester) async {
    var toques = 0;
    await tester.pumpWidget(covbApp(
      Scaffold(
        body: NcPrimaryButton(
          label: 'Pagar',
          loading: true,
          onPressed: () => toques++,
        ),
      ),
      theme: AppTheme.light,
    ));

    await tester.tap(find.byType(ElevatedButton));
    await tester.pump();

    expect(toques, 0);
    expect(find.byType(CircularProgressIndicator), findsOneWidget);
  });

  testWidgets('con la acción disponible la dispara', (tester) async {
    var toques = 0;
    await tester.pumpWidget(covbApp(
      Scaffold(
        body: NcPrimaryButton(label: 'Pagar', onPressed: () => toques++),
      ),
      theme: AppTheme.light,
    ));

    await tester.tap(find.byType(ElevatedButton));
    await tester.pump();

    expect(toques, 1);
  });
}
