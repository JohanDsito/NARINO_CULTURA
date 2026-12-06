import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:narino_cultura/core/theme/app_theme.dart';
import 'package:narino_cultura/features/artworks/domain/artwork_as_favorite.dart';
import 'package:narino_cultura/features/marketplace/presentation/screens/favorites_screen/favorite_card.dart';

import '../../../support/covb_api.dart';
import '../../../support/covb_app.dart';
import '../../../support/imagen_respaldo.dart';
import '../../../support/pantalla_movil.dart';
import '../../../support/test_helpers.dart';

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

  for (final e in {'en_subasta': 'En subasta', 'vendida': 'Vendida'}.entries) {
    testWidgets('la tarjeta de Favoritos marca las obras ${e.value}',
        (tester) async {
      await montar(
          tester,
          FavoriteCard(
              fav: testArtwork(estado: e.key).toFavorite(), onRemove: () {}));
      expect(find.text(e.value), findsOneWidget);
    });
  }

  testWidgets('una obra disponible no lleva insignia en Favoritos',
      (tester) async {
    await montar(
        tester,
        FavoriteCard(
            fav: testArtwork(titulo: 'Libre').toFavorite(), onRemove: () {}));
    expect(find.text('Libre'), findsOneWidget);
    expect(find.text('Vendida'), findsNothing);
    expect(find.text('En subasta'), findsNothing);
  });

  testWidgets('la foto que ya cargó se ve completa, sin recortar', (tester) async {
    await montar(
        tester,
        FavoriteCard(
            fav: testArtwork(imagenes: const ['http://x/obra.png']).toFavorite(), onRemove: () {}));
    final r = RespaldosDeImagen(tester);
    await r.mostrar(r.cargada);
    RespaldosDeImagen.esperarFotoCompleta(tester);
  });
}
