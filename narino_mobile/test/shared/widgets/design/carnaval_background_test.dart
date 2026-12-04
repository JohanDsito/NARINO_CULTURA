import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:narino_cultura/core/theme/app_theme.dart';
import 'package:narino_cultura/shared/widgets/design/design.dart';

void main() {
  Future<void> pintar(WidgetTester tester, ThemeData tema) async {
    await tester.pumpWidget(MaterialApp(
      theme: tema,
      // Sin `const`: así el constructor corre en la prueba (con `const` se resuelve al compilar)
      home: Scaffold(body: CarnavalBackground(key: UniqueKey())),
    ));
  }

  Finder dentro(Type tipo) => find.descendant(
      of: find.byType(CarnavalBackground), matching: find.byType(tipo));

  for (final (nombre, tema) in [
    ('claro', AppTheme.light),
    ('oscuro', AppTheme.dark),
  ]) {
    testWidgets('tema $nombre: solo cuatro orbes quietos, sin formas ni '
        'partículas que se muevan', (tester) async {
      await pintar(tester, tema);

      final orbes = tester.widgetList<Container>(dentro(Container)).where(
          (c) => (c.decoration as BoxDecoration?)?.shape == BoxShape.circle);
      expect(orbes, hasLength(4));
      expect(dentro(CustomPaint), findsNothing);
      expect(dentro(RotationTransition), findsNothing);
      expect(dentro(Transform), findsNothing);
      expect(tester.hasRunningAnimations, isFalse);
    });
  }

  testWidgets('no recibe toques y el lector de pantalla no lo lee',
      (tester) async {
    await pintar(tester, AppTheme.light);
    expect(tester.widget<IgnorePointer>(dentro(IgnorePointer).first).ignoring,
        isTrue);
    expect(dentro(ExcludeSemantics), findsOneWidget);
  });
}
