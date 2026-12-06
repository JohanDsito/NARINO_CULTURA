import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:narino_cultura/app.dart';
import 'package:narino_cultura/main.dart' as app;

void main() {
  testWidgets('main() prepara la plataforma y monta la app', (tester) async {
    // Al abrir, la app mira si hay sesión guardada: sin este almacén, con la suite cargada esa lectura llegaba
    // después de la prueba y la hacía fallar
    FlutterSecureStorage.setMockInitialValues({});
    await tester.runAsync(app.main);
    await tester.pump();

    expect(find.byType(NarinoCulturaApp), findsOneWidget);
    expect(find.byType(MaterialApp), findsOneWidget);

    await tester.pumpWidget(const SizedBox());
  });
}
