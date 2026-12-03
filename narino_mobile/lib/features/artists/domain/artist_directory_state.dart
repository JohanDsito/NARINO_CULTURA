import '../../../shared/directorio/filtros_directorio.dart';
import '../../profile/domain/profile_model.dart';

/// Estado del directorio de artistas: lista paginada con búsqueda en el servidor.
class ArtistDirectoryState {
  const ArtistDirectoryState({
    this.artists = const [],
    this.search = '',
    this.filtros = const FiltrosDirectorio(),
    this.page = 0,
    this.total = 0,
    this.hasMore = false,
    this.isLoading = false,
    this.isLoadingMore = false,
    this.errorMessage,
  });

  final List<ProfileModel> artists;
  final String search;

  /// Disciplina, ciudad, oficio, respaldo y orden (V-0034).
  final FiltrosDirectorio filtros;

  /// Última página cargada (0 = aún ninguna).
  final int page;

  /// Total de artistas que cumplen la búsqueda (`count` del servidor).
  final int total;
  final bool hasMore;
  final bool isLoading;
  final bool isLoadingMore;
  final String? errorMessage;

  bool get hasError => errorMessage != null;

  ArtistDirectoryState copyWith({
    List<ProfileModel>? artists,
    String? search,
    FiltrosDirectorio? filtros,
    int? page,
    int? total,
    bool? hasMore,
    bool? isLoading,
    bool? isLoadingMore,
    String? errorMessage,
    bool clearError = false,
  }) =>
      ArtistDirectoryState(
        artists: artists ?? this.artists,
        search: search ?? this.search,
        filtros: filtros ?? this.filtros,
        page: page ?? this.page,
        total: total ?? this.total,
        hasMore: hasMore ?? this.hasMore,
        isLoading: isLoading ?? this.isLoading,
        isLoadingMore: isLoadingMore ?? this.isLoadingMore,
        errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
      );
}
