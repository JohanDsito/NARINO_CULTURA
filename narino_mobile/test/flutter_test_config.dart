import 'dart:async';

import 'package:flutter_test/flutter_test.dart';

import 'support/fuentes_reales.dart';

/// Toda la suite corre con la fuente real de la app (Inter), no con Ahem, y
/// sin tocar la red para bajar fuentes.
Future<void> testExecutable(FutureOr<void> Function() testMain) async {
  TestWidgetsFlutterBinding.ensureInitialized();
  await cargarFuentesReales();
  servirFuentesSinRed();
  await testMain();
}
