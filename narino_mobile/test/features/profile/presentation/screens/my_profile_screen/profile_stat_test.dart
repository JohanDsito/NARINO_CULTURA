import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:narino_cultura/core/theme/app_theme.dart';
import 'package:narino_cultura/features/profile/presentation/screens/my_profile_screen/profile_stat.dart';

void main() {
  // RNF09 (a): el contador del perfil se toca en un área de 48 de alto y TalkBack lo lee una vez
  testWidgets('mide al menos 48 de alto y se anuncia una sola vez', (tester) async {
    final semantica = tester.ensureSemantics();
    var tocado = 0;
    await tester.pumpWidget(MaterialApp(
      theme: AppTheme.light,
      home: Scaffold(
        body: Row(children: [ProfileStat(valor: '3', label: 'Obras', onTap: () => tocado++)]),
      ),
    ));
    await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
    expect(tester.getSize(find.byType(ProfileStat)).height, greaterThanOrEqualTo(48));
    expect(find.bySemanticsLabel('3 Obras'), findsOneWidget);
    expect(find.bySemanticsLabel(RegExp('Obras.*Obras', dotAll: true)), findsNothing);
    await tester.tap(find.byType(ProfileStat));
    expect(tocado, 1);
    semantica.dispose();
  });
}
