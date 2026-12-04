import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

const _channel = MethodChannel('plugins.flutter.io/path_provider');

/// `path_provider` responde con una carpeta temporal propia de la prueba, para
/// que `CachedNetworkImage` pueda armar su caché sin plugins nativos. La
/// descarga en sí falla (en `flutter test` todo HTTP responde 400) y el widget
/// cae a su `errorWidget`.
void installMktFakePathProvider() {
  final dir = Directory.systemTemp.createTempSync('mkt_cache_').path;
  TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
      .setMockMethodCallHandler(_channel, (call) async => dir);
  addTearDown(() {
    try {
      Directory(dir).deleteSync(recursive: true);
    } catch (_) {}
  });
}

/// Espera a que la descarga simulada falle (de verdad, fuera del reloj falso)
/// y deja correr el temporizador de limpieza de la caché (10 s), para que el
/// widget muestre su `errorWidget` y no queden temporizadores pendientes.
Future<void> esperarFalloDeImagenesMkt(WidgetTester tester) async {
  for (var i = 0; i < 10; i++) {
    await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 200)));
    await tester.pump(const Duration(milliseconds: 300));
  }
  await tester.pump(const Duration(seconds: 11));
}
