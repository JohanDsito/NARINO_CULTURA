import '../../../shared/directorio/filtros_directorio.dart';
import 'musician_model.dart';

// ─── Lista de músicos ─────────────────────────────────────────────────────────

/// Estado del directorio de músicos: lista paginada con búsqueda y filtros en el servidor.
class MusicianListState {
  const MusicianListState({
    this.musicians = const [],
    this.isLoading = false,
    this.isLoadingMore = false,
    this.errorMessage,
    this.search = '',
    this.filtros = const FiltrosDirectorio(),
    this.page = 0,
    this.total = 0,
    this.hasMore = false,
  });

  final List<MusicianModel> musicians;
  final bool isLoading;
  final bool isLoadingMore;
  final String? errorMessage;
  final String search;

  /// Género, ciudad, tipo de agrupación, verificado y orden (V-0034).
  final FiltrosDirectorio filtros;

  /// Última página cargada (0 = aún ninguna).
  final int page;

  /// Total de músicos que cumplen la búsqueda y los filtros (`count` del servidor).
  final int total;
  final bool hasMore;

  bool get hasError => errorMessage != null;

  MusicianListState copyWith({
    List<MusicianModel>? musicians,
    bool? isLoading,
    bool? isLoadingMore,
    String? errorMessage,
    bool clearError = false,
    String? search,
    FiltrosDirectorio? filtros,
    int? page,
    int? total,
    bool? hasMore,
  }) {
    return MusicianListState(
      musicians: musicians ?? this.musicians,
      isLoading: isLoading ?? this.isLoading,
      isLoadingMore: isLoadingMore ?? this.isLoadingMore,
      errorMessage: clearError ? null : errorMessage ?? this.errorMessage,
      search: search ?? this.search,
      filtros: filtros ?? this.filtros,
      page: page ?? this.page,
      total: total ?? this.total,
      hasMore: hasMore ?? this.hasMore,
    );
  }
}
