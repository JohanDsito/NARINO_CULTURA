import 'package:flutter_test/flutter_test.dart';
import 'package:narino_cultura/features/artworks/domain/artwork_as_favorite.dart';

import '../../../support/test_helpers.dart';

void main() {
  test('toFavorite copia los datos de la obra y usa la primera imagen', () {
    final fav = testArtwork(
      id: '5',
      titulo: 'Máscara',
      artistaNombre: 'Ana',
      estado: 'vendida',
      precio: 900,
      imagenes: const ['a.png', 'b.png'],
    ).toFavorite();
    expect(fav.obraId, '5');
    expect(fav.obraTitulo, 'Máscara');
    expect(fav.artistaNombre, 'Ana');
    expect(fav.estado, 'vendida');
    expect(fav.precio, 900);
    expect(fav.imagenUrl, 'a.png');
  });

  test('sin imágenes la URL queda nula', () {
    expect(testArtwork().toFavorite().imagenUrl, isNull);
  });
}
