import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:narino_cultura/core/theme/app_theme.dart';
import 'package:narino_cultura/features/auctions/presentation/widgets/subasta_ui.dart';

import '../../../support/imagen_respaldo.dart';
import '../support/auc_install_fake_path_provider.dart';

Widget _app(String? url) => MaterialApp(
      theme: AppTheme.light,
      home: Scaffold(body: SizedBox(width: 120, height: 120, child: SubastaImage(url: url))),
    );

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('sin URL (nula o vacía) muestra el respaldo con el martillo',
      (tester) async {
    for (final url in [null, '']) {
      await tester.pumpWidget(_app(url));
      expect(find.byType(CachedNetworkImage), findsNothing);
      expect(find.byIcon(Icons.gavel_rounded), findsOneWidget);
    }
  });

  testWidgets('con URL pide la imagen y si no se puede descargar queda el '
      'respaldo', (tester) async {
    installAucFakePathProvider();
    await tester.pumpWidget(_app('https://img.test/obra.png'));
    expect(find.byType(CachedNetworkImage), findsOneWidget);
    // Antes de que llegue la imagen ya se ve el respaldo (placeholder).
    expect(find.byIcon(Icons.gavel_rounded), findsOneWidget);

    // En pruebas no hay red ni almacenamiento: la descarga falla y se
    // mantiene el respaldo (errorWidget).
    await esperarFalloDeImagenesAuc(tester);

    expect(find.byIcon(Icons.gavel_rounded), findsOneWidget);
  });

  testWidgets('la foto que ya cargó se ve completa, sin recortar, sobre la misma foto desenfocada', (tester) async {
    installAucFakePathProvider();
    await tester.pumpWidget(_app('https://img.test/obra.png'));
    final r = RespaldosDeImagen(tester);
    await r.mostrar(r.cargada);
    RespaldosDeImagen.esperarFotoCompletaDesenfocada(tester);
  });
}
