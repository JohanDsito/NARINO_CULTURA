import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:narino_cultura/core/theme/app_theme.dart';
import 'package:narino_cultura/features/artworks/presentation/screens/artwork_detail_screen/detail_header.dart';
import 'package:narino_cultura/features/artworks/presentation/screens/catalog_screen/artwork_card.dart';
import 'package:narino_cultura/features/artworks/presentation/screens/my_artworks_screen/my_artwork_card.dart';

import '../../../../support/covb_api.dart';
import '../../../../support/covb_app.dart';
import '../../../../support/pantalla_movil.dart';
import '../../../../support/test_helpers.dart';

void main() {
  setUp(() => covbInstalarApi((_) => (status: 200, data: <String, dynamic>{})));

  Future<void> montar(WidgetTester tester, Widget w) async {
    pantallaMovil(tester);
    await tester.pumpWidget(covbApp(
      Scaffold(
          body: SingleChildScrollView(
              child:
                  Center(child: SizedBox(width: 240, height: 320, child: w)))),
      theme: AppTheme.light,
    ));
  }

  const etiquetas = {
    'en_subasta': 'En subasta',
    'vendida': 'Vendida',
    'inactiva': 'Inactiva',
  };

  for (final e in etiquetas.entries) {
    testWidgets('el encabezado del detalle marca las obras ${e.value}',
        (tester) async {
      await montar(tester, DetailHeader(artwork: testArtwork(estado: e.key)));
      expect(find.text(e.value), findsOneWidget);
    });

    testWidgets('la tarjeta de Mis obras marca las obras ${e.value}',
        (tester) async {
      await montar(
          tester,
          MyArtworkCard(
            artwork: testArtwork(estado: e.key),
            onEdit: () {},
            onAuction: () {},
            onDelete: () {},
          ));
      expect(find.text(e.value), findsWidgets);
    });
  }

  for (final e in {'en_subasta': 'En subasta', 'vendida': 'Vendida'}.entries) {
    testWidgets('la tarjeta del catálogo marca las obras ${e.value}',
        (tester) async {
      await montar(
          tester, CatalogArtworkCard(artwork: testArtwork(estado: e.key)));
      expect(find.text(e.value), findsWidgets);
    });
  }

  testWidgets('el encabezado de una obra disponible dice Disponible',
      (tester) async {
    await montar(tester, DetailHeader(artwork: testArtwork()));
    expect(find.text('Disponible'), findsOneWidget);
  });

  testWidgets('la tarjeta del catálogo no marca las obras disponibles',
      (tester) async {
    await montar(tester, CatalogArtworkCard(artwork: testArtwork()));
    expect(find.text('En subasta'), findsNothing);
    expect(find.text('Vendida'), findsNothing);
  });
}
