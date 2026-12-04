import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:narino_cultura/app.dart';
import 'package:narino_cultura/main.dart' as app;

void main() {
  testWidgets('main() prepara la plataforma y monta la app', (tester) async {
    await tester.runAsync(app.main);
    await tester.pump();

    expect(find.byType(NarinoCulturaApp), findsOneWidget);
    expect(find.byType(MaterialApp), findsOneWidget);

    await tester.pumpWidget(const SizedBox());
  });
}
