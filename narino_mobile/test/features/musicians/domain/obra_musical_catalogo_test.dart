import 'package:flutter_test/flutter_test.dart';
import 'package:narino_cultura/features/musicians/domain/catalogo_musical_state.dart';
import 'package:narino_cultura/features/musicians/domain/obra_musical_catalogo.dart';

void main() {
  group('ObraMusicalCatalogo.fromJson', () {
    test('lee la obra y quién la hizo', () {
      final o = ObraMusicalCatalogo.fromJson({
        'id': 'w1',
        'title': 'Guaneña',
        'created_at': '2026-12-06T15:00:00Z',
        'musician_name': 'Banda del Galeras',
        'musician_slug': 'banda-del-galeras',
        'musician_image_url': '  https://img.test/b.jpg ',
      });
      expect(o.obra.id, 'w1');
      expect(o.obra.createdAt, DateTime.utc(2026, 12, 6, 15));
      expect(o.musicianName, 'Banda del Galeras');
      expect(o.musicianSlug, 'banda-del-galeras');
      expect(o.musicianImageUrl, 'https://img.test/b.jpg');
    });

    test('sin foto (vacía o ausente) queda null, y sin músico, textos vacíos',
        () {
      expect(
          ObraMusicalCatalogo.fromJson({'id': 'w', 'musician_image_url': ''})
              .musicianImageUrl,
          isNull);
      final o = ObraMusicalCatalogo.fromJson({'id': 'w'});
      expect(o.musicianImageUrl, isNull);
      expect(o.musicianName, '');
      expect(o.musicianSlug, '');
    });
  });

  group('CatalogoMusicalState.copyWith', () {
    test('cambia solo lo indicado, y clearError quita el error', () {
      const base = CatalogoMusicalState(
          errorMessage: 'x', search: 'a', page: 2, total: 5, hasMore: true);
      final c = base.copyWith(isLoading: true);
      expect(c.isLoading, isTrue);
      expect(c.errorMessage, 'x');
      expect(c.hasError, isTrue);
      expect((c.search, c.page, c.total, c.hasMore), ('a', 2, 5, true));
      final limpio = base.copyWith(clearError: true, isLoadingMore: true);
      expect(limpio.hasError, isFalse);
      expect(limpio.isLoadingMore, isTrue);
    });
  });
}
