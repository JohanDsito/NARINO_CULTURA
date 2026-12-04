import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:narino_cultura/core/theme/app_theme.dart';
import 'package:narino_cultura/features/marketplace/presentation/widgets/tienda_ui.dart';

import '../support/mkt_install_fake_path_provider.dart';

Widget _app(Widget child) => MaterialApp(
      theme: AppTheme.light,
      home: Scaffold(body: Center(child: child)),
    );

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('sin URL (nula o vacía) muestra el respaldo con la paleta',
      (tester) async {
    for (final url in <String?>[null, '']) {
      await tester.pumpWidget(_app(ObraThumb(url: url, size: 80)));
      expect(find.byType(CachedNetworkImage), findsNothing);
      expect(find.byIcon(Icons.palette_outlined), findsOneWidget);
      expect(tester.getSize(find.byType(ObraThumb)), const Size(80, 80));
    }
  });

  testWidgets('con URL pide la imagen y mientras no llega deja el respaldo',
      (tester) async {
    installMktFakePathProvider();
    await tester.pumpWidget(_app(const ObraThumb(url: 'https://img.test/a.png')));

    expect(find.byType(CachedNetworkImage), findsOneWidget);
    expect(find.byIcon(Icons.palette_outlined), findsOneWidget);

    // En pruebas toda descarga falla (HTTP 400): se mantiene el respaldo.
    await esperarFalloDeImagenesMkt(tester);
    expect(find.byIcon(Icons.palette_outlined), findsOneWidget);
  });
}
