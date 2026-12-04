import 'package:flutter/painting.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:narino_cultura/core/theme/app_typography.dart';

/// Las pruebas no deben tocar la red para las fuentes: google_fonts las
/// encuentra "empacadas" (ver `test/support/fuentes_reales.dart`).
void main() {
  test('la configuración de las pruebas impide bajar fuentes', () {
    expect(GoogleFonts.config.allowRuntimeFetching, isFalse);
  });

  testWidgets('cada peso que usa la app se carga de los assets, sin red',
      (tester) async {
    final estilos = [
      GoogleFonts.inter(fontWeight: FontWeight.w300),
      GoogleFonts.inter(),
      GoogleFonts.inter(fontWeight: FontWeight.w500),
      GoogleFonts.inter(fontWeight: FontWeight.w600),
      GoogleFonts.inter(fontWeight: FontWeight.w700),
      GoogleFonts.inter(fontWeight: FontWeight.w800),
      GoogleFonts.inter(fontWeight: FontWeight.w900),
      GoogleFonts.inter(fontStyle: FontStyle.italic),
      AppTypography.bodyMedium(color: const Color(0xFF000000)),
    ];
    // Espera real: google_fonts carga cada variante en segundo plano.
    await tester.runAsync(() => GoogleFonts.pendingFonts(estilos));

    // Con la red prohibida, una variante que no estuviera empacada haría fallar
    // `pendingFonts` con la excepción de google_fonts.
    expect(tester.takeException(), isNull);
  });
}
