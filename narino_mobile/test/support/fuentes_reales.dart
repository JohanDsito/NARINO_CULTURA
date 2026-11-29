import 'dart:io';

import 'package:flutter/services.dart';

/// Familias que usa la app (google_fonts nombra cada peso por separado).
const _familias = [
  'Inter_300',
  'Inter_regular',
  'Inter_500',
  'Inter_600',
  'Inter_700',
  'Inter_800',
  'Inter_300italic',
];

/// Carga Inter (la fuente real de la app, licencia OFL en `test/fonts`) en
/// lugar de Ahem, cuyos glifos miden 1 em de ancho y provocan desbordes que no
/// existen en el teléfono. `test/flutter_test_config.dart` lo hace para toda
/// la suite.
Future<void> cargarFuentesReales() async {
  final bytes = File('test/fonts/Inter.ttf').readAsBytesSync();
  final datos = ByteData.view(Uint8List.fromList(bytes).buffer);
  for (final familia in _familias) {
    final cargador = FontLoader(familia)..addFont(Future.value(datos));
    await cargador.load();
  }
}
