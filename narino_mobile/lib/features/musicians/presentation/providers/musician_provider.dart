import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/musician_repository.dart';
import '../../domain/musician_model.dart';
import '../../domain/musician_list_state.dart';
import '../../../../core/providers/sin_estado_tras_desechar.dart';
import '../../../../shared/directorio/filtros_directorio.dart';

export '../../domain/musician_list_state.dart';

export '../../domain/seguidos_state.dart';

export 'seguidos_provider.dart';

final musicianRepositoryProvider = Provider<MusicianRepository>(
  (ref) => MusicianRepository(),
);

// ─── Géneros ──────────────────────────────────────────────────────────────────

final musicGenresProvider =
    FutureProvider.autoDispose<List<MusicGenreModel>>((ref) async {
  return ref.read(musicianRepositoryProvider).getGenres();
});

/// Las ciudades para el filtro (V-0034). Si no llegan, el panel solo ofrece «Todas».
final musicianFilterCitiesProvider =
    FutureProvider.autoDispose<List<String>>((ref) async {
  return ref.read(musicianRepositoryProvider).getFilterCities();
});

final musicianListProvider =
    StateNotifierProvider<MusicianListNotifier, MusicianListState>(
  (ref) => MusicianListNotifier(ref.read(musicianRepositoryProvider)),
);

class MusicianListNotifier extends StateNotifier<MusicianListState>
    with SinEstadoTrasDesechar<MusicianListState> {
  MusicianListNotifier(this._repo) : super(const MusicianListState()) {
    load();
  }

  final MusicianRepository _repo;

  /// Cada búsqueda nueva invalida las respuestas que aún no llegaron.
  int _consulta = 0;

  /// Carga la primera página con la búsqueda y los filtros actuales.
  Future<void> load() async {
    final consulta = ++_consulta;
    state =
        state.copyWith(isLoading: true, isLoadingMore: false, clearError: true);
    try {
      final p = await _repo.getMusicians(
        search: state.search.isEmpty ? null : state.search,
        filtros: state.filtros.valores,
      );
      if (consulta != _consulta) return;
      state = state.copyWith(
        isLoading: false,
        musicians: p.musicians,
        page: 1,
        total: p.total,
        hasMore: p.hasMore,
      );
    } catch (e) {
      if (consulta != _consulta) return;
      state = state.copyWith(isLoading: false, errorMessage: e.toString());
    }
  }

  /// Pide la página siguiente y la agrega al final. Un fallo deja lo cargado y muestra el error.
  Future<void> loadMore() async {
    if (!state.hasMore || state.isLoading || state.isLoadingMore) return;
    final consulta = _consulta;
    state = state.copyWith(isLoadingMore: true, clearError: true);
    try {
      final p = await _repo.getMusicians(
        search: state.search.isEmpty ? null : state.search,
        filtros: state.filtros.valores,
        page: state.page + 1,
      );
      if (consulta != _consulta) return;
      state = state.copyWith(
        isLoadingMore: false,
        musicians: [...state.musicians, ...p.musicians],
        page: state.page + 1,
        total: p.total,
        hasMore: p.hasMore,
      );
    } catch (e) {
      if (consulta != _consulta) return;
      state = state.copyWith(isLoadingMore: false, errorMessage: e.toString());
    }
  }

  void setSearch(String value) {
    state = state.copyWith(search: value);
    load();
  }

  void setFiltros(FiltrosDirectorio filtros) {
    if (filtros == state.filtros) return;
    state = state.copyWith(filtros: filtros);
    load();
  }

  /// «Ver todos»: sin búsqueda ni filtros.
  void clearFilters() {
    state = const MusicianListState();
    load();
  }
}

// ─── Detalle de músico ────────────────────────────────────────────────────────

final musicianDetailProvider =
    FutureProvider.autoDispose.family<MusicianModel, String>((ref, slug) async {
  return ref.read(musicianRepositoryProvider).getMusicianDetail(slug);
});

final musicianWorksProvider = FutureProvider.autoDispose
    .family<List<MusicalWorkModel>, String>((ref, slug) async {
  return ref.read(musicianRepositoryProvider).getMusicianWorks(slug);
});

final musicianReviewsProvider = FutureProvider.autoDispose
    .family<List<MusicianReviewModel>, String>((ref, slug) async {
  return ref.read(musicianRepositoryProvider).getMusicianReviews(slug);
});

// ─── Perfil propio del músico (slug) ─────────────────────────────────────────

/// Devuelve el slug del perfil de músico del usuario autenticado, o null si
/// todavía no ha creado su perfil musical.
final myMusicianSlugProvider = FutureProvider.autoDispose<String?>((ref) async {
  final profile = await ref.read(musicianRepositoryProvider).getMyProfile();
  return profile?.slug;
});
