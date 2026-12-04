// herramienta de diseño (V-0037, G, RF48): «Términos y condiciones» y «Actualizamos los términos y la política».
// Se corre como dice preview_support.dart (OUT, FONTS e ICONS).
import 'package:flutter_test/flutter_test.dart';
import 'package:narino_cultura/features/legal/domain/legal_info.dart';
import 'package:narino_cultura/features/legal/presentation/providers/legal_providers.dart';
import 'package:narino_cultura/features/legal/presentation/screens/aceptacion_legal_screen.dart';
import 'package:narino_cultura/features/legal/presentation/screens/terminos_screen.dart';

import 'preview_support.dart';

void main() {
  setUpAll(loadPreviewFonts);
  final legal = legalInfoProvider
      .overrideWith((ref) async => const LegalInfo(terminos: '1.0', privacidad: '1.7', comision: '0'));

  for (final dark in [false, true]) {
    final modo = dark ? 'oscuro' : 'claro';

    testWidgets('términos ($modo)', (tester) async {
      await capture(tester,
          name: 'app_terminos', dark: dark, height: 1250, overrides: [legal], home: const TerminosScreen());
    });

    testWidgets('actualizamos ($modo)', (tester) async {
      await capture(tester, name: 'app_actualizamos', dark: dark, home: const AceptacionLegalScreen());
    });
  }
}
