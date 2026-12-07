import 'obra_musical_catalogo.dart';

/// Estado de la pestaña «Obras musicales» del catálogo: lista paginada en orden de llegada, con búsqueda.
class CatalogoMusicalState {
  const CatalogoMusicalState({
    this.obras = const [],
    this.isLoading = false,
    this.isLoadingMore = false,
    this.errorMessage,
    this.search = '',
    this.page = 0,
    this.total = 0,
    this.hasMore = false,
  });

  final List<ObraMusicalCatalogo> obras;
  final bool isLoading;
  final bool isLoadingMore;
  final String? errorMessage;
  final String search;

  /// Última página cargada (0 = aún ninguna).
  final int page;

  /// Total de obras que cumplen la búsqueda (`count` del servidor).
  final int total;
  final bool hasMore;

  bool get hasError => errorMessage != null;

  CatalogoMusicalState copyWith({
    List<ObraMusicalCatalogo>? obras,
    bool? isLoading,
    bool? isLoadingMore,
    String? errorMessage,
    bool clearError = false,
    String? search,
    int? page,
    int? total,
    bool? hasMore,
  }) {
    return CatalogoMusicalState(
      obras: obras ?? this.obras,
      isLoading: isLoading ?? this.isLoading,
      isLoadingMore: isLoadingMore ?? this.isLoadingMore,
      errorMessage: clearError ? null : errorMessage ?? this.errorMessage,
      search: search ?? this.search,
      page: page ?? this.page,
      total: total ?? this.total,
      hasMore: hasMore ?? this.hasMore,
    );
  }
}
