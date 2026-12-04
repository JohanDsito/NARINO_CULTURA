import 'package:flutter_test/flutter_test.dart';
import 'package:narino_cultura/features/artworks/domain/artwork_state.dart';

void main() {
  test('valores por defecto: sin filtros, sin error, sin más páginas', () {
    const s = ArtworkState();
    expect(s.status, ArtworkStatus.initial);
    expect(s.isLoading, isFalse);
    expect(s.hasMore, isFalse);
    expect(s.hasError, isFalse);
    expect(s.hayFiltrosActivos, isFalse);
    expect(s.filtrosPanelActivos, 0);
  });

  test('hasMore compara cargadas con el total', () {
    expect(
        const ArtworkState(cargadas: 20, totalResultados: 45).hasMore, isTrue);
    expect(
        const ArtworkState(cargadas: 45, totalResultados: 45).hasMore, isFalse);
  });

  test('hasError exige mensaje no vacío', () {
    expect(const ArtworkState(errorMessage: 'x').hasError, isTrue);
    expect(const ArtworkState(errorMessage: '').hasError, isFalse);
  });

  test('filtrosPanelActivos cuenta categoría, técnica, precio y orden', () {
    expect(
      const ArtworkState(
        categoriaFiltro: '1',
        tecnicaFiltro: 'Tamo',
        precioMaxFiltro: 5,
        ordenarPor: 'precio_asc',
      ).filtrosPanelActivos,
      4,
    );
    expect(const ArtworkState(precioMinFiltro: 1).filtrosPanelActivos, 1);
  });

  test('hayFiltrosActivos reconoce cada filtro', () {
    expect(const ArtworkState(busqueda: 'a').hayFiltrosActivos, isTrue);
    expect(const ArtworkState(categoriaFiltro: '1').hayFiltrosActivos, isTrue);
    expect(const ArtworkState(tecnicaFiltro: 't').hayFiltrosActivos, isTrue);
    expect(const ArtworkState(precioMinFiltro: 1).hayFiltrosActivos, isTrue);
    expect(const ArtworkState(precioMaxFiltro: 1).hayFiltrosActivos, isTrue);
    expect(const ArtworkState(soloFavoritos: true).hayFiltrosActivos, isTrue);
    expect(const ArtworkState(ordenarPor: 'precio_asc').hayFiltrosActivos,
        isFalse);
  });

  group('copyWith', () {
    const base = ArtworkState(
      status: ArtworkStatus.loaded,
      errorMessage: 'e',
      loadMoreError: 'm',
      categoriaFiltro: '1',
      tecnicaFiltro: 't',
      precioMinFiltro: 1,
      precioMaxFiltro: 2,
    );

    test('conserva lo no indicado', () {
      final c = base.copyWith(page: 3);
      expect(c.page, 3);
      expect(c.errorMessage, 'e');
      expect(c.categoriaFiltro, '1');
      expect(c.precioMaxFiltro, 2);
    });

    test('los clear* borran el campo correspondiente', () {
      final c = base.copyWith(
        clearError: true,
        clearLoadMoreError: true,
        clearCategoriaFiltro: true,
        clearTecnicaFiltro: true,
        clearPrecio: true,
      );
      expect(c.errorMessage, isNull);
      expect(c.loadMoreError, isNull);
      expect(c.categoriaFiltro, isNull);
      expect(c.tecnicaFiltro, isNull);
      expect(c.precioMinFiltro, isNull);
      expect(c.precioMaxFiltro, isNull);
    });

    test('asigna todos los campos indicados', () {
      final c = base.copyWith(
        status: ArtworkStatus.loading,
        artworks: const [],
        totalResultados: 9,
        cargadas: 4,
        isLoadingMore: true,
        busqueda: 'q',
        categoriaFiltro: '2',
        tecnicaFiltro: 'u',
        precioMinFiltro: 5,
        precioMaxFiltro: 6,
        ordenarPor: 'relevancia',
        soloFavoritos: true,
      );
      expect(c.isLoading, isTrue);
      expect(c.totalResultados, 9);
      expect(c.cargadas, 4);
      expect(c.isLoadingMore, isTrue);
      expect(c.busqueda, 'q');
      expect(c.categoriaFiltro, '2');
      expect(c.ordenarPor, 'relevancia');
      expect(c.soloFavoritos, isTrue);
    });
  });
}
