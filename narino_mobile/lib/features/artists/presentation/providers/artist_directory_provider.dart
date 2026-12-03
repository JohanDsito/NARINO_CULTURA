import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/artist_directory_repository.dart';
import '../../../../shared/directorio/filtros_directorio.dart';
import '../../domain/artist_directory_state.dart';
import '../../domain/opciones_filtro_artistas.dart';

export '../../domain/artist_directory_state.dart';
export '../../domain/opciones_filtro_artistas.dart';

final artistDirectoryRepositoryProvider =
    Provider<ArtistDirectoryRepository>((ref) => ArtistDirectoryRepository());

/// Los valores para los filtros (V-0034). Si no llegan, el panel solo ofrece «Todas».
final artistFilterOptionsProvider =
    FutureProvider.autoDispose<OpcionesFiltroArtistas>(
  (ref) => ref.read(artistDirectoryRepositoryProvider).getFilterOptions(),
);

/// Se descarta al salir de la pantalla: al volver empieza de la primera página.
final artistDirectoryProvider = StateNotifierProvider.autoDispose<
    ArtistDirectoryNotifier, ArtistDirectoryState>(
  (ref) => ArtistDirectoryNotifier(ref.read(artistDirectoryRepositoryProvider)),
);

class ArtistDirectoryNotifier extends StateNotifier<ArtistDirectoryState> {
  ArtistDirectoryNotifier(this._repo) : super(const ArtistDirectoryState()) {
    load();
  }

  final ArtistDirectoryRepository _repo;

  /// Cada búsqueda nueva invalida las respuestas que aún no llegaron.
  int _consulta = 0;

  /// Carga la primera página con la búsqueda actual.
  Future<void> load() async {
    final consulta = ++_consulta;
    state =
        state.copyWith(isLoading: true, isLoadingMore: false, clearError: true);
    try {
      final p = await _repo.getArtists(
        search: state.search.isEmpty ? null : state.search,
        filtros: state.filtros.valores,
      );
      if (consulta != _consulta || !mounted) return;
      state = state.copyWith(
        isLoading: false,
        artists: p.artists,
        page: 1,
        total: p.total,
        hasMore: p.hasMore,
      );
    } catch (e) {
      if (consulta != _consulta || !mounted) return;
      state = state.copyWith(
          isLoading: false, artists: const [], errorMessage: e.toString());
    }
  }

  /// Pide la página siguiente y la agrega al final. Un fallo deja lo cargado y
  /// muestra el error; tocar "Reintentar" vuelve a pedir la misma página.
  Future<void> loadMore() async {
    if (!state.hasMore || state.isLoading || state.isLoadingMore) return;
    final consulta = _consulta;
    state = state.copyWith(isLoadingMore: true, clearError: true);
    try {
      final p = await _repo.getArtists(
        search: state.search.isEmpty ? null : state.search,
        filtros: state.filtros.valores,
        page: state.page + 1,
      );
      if (consulta != _consulta || !mounted) return;
      state = state.copyWith(
        isLoadingMore: false,
        artists: [...state.artists, ...p.artists],
        page: state.page + 1,
        total: p.total,
        hasMore: p.hasMore,
      );
    } catch (e) {
      if (consulta != _consulta || !mounted) return;
      state = state.copyWith(isLoadingMore: false, errorMessage: e.toString());
    }
  }

  void setSearch(String value) {
    if (value == state.search) return;
    state = state.copyWith(search: value);
    load();
  }

  void setFiltros(FiltrosDirectorio filtros) {
    if (filtros == state.filtros) return;
    state = state.copyWith(filtros: filtros);
    load();
  }

  /// «Ver todos»: sin búsqueda ni filtros, con una sola petición.
  void verTodos() {
    state = state.copyWith(search: '', filtros: const FiltrosDirectorio());
    load();
  }
}
