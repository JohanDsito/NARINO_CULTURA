import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/providers/sin_estado_tras_desechar.dart';
import '../../data/musician_repository.dart';
import '../../domain/catalogo_musical_state.dart';
import 'musician_provider.dart';

export '../../domain/catalogo_musical_state.dart';

/// Catálogo de obras musicales. Se crea (y carga su primera página) la primera vez que se abre la pestaña.
final catalogoMusicalProvider =
    StateNotifierProvider<CatalogoMusicalNotifier, CatalogoMusicalState>(
  (ref) => CatalogoMusicalNotifier(ref.read(musicianRepositoryProvider)),
);

/// `true` si el catálogo muestra las obras musicales; se conserva al cambiar de pestaña de la app.
final catalogoEnMusicaProvider = StateProvider<bool>((ref) => false);

class CatalogoMusicalNotifier extends StateNotifier<CatalogoMusicalState>
    with SinEstadoTrasDesechar<CatalogoMusicalState> {
  CatalogoMusicalNotifier(this._repo) : super(const CatalogoMusicalState()) {
    load();
  }

  final MusicianRepository _repo;

  /// Cada búsqueda nueva invalida las respuestas que aún no llegaron.
  int _consulta = 0;

  /// Carga la primera página con la búsqueda actual.
  Future<void> load() async {
    final consulta = ++_consulta;
    state =
        state.copyWith(isLoading: true, isLoadingMore: false, clearError: true);
    try {
      final p = await _repo.getWorksCatalog(
          search: state.search.isEmpty ? null : state.search);
      if (consulta != _consulta) return;
      state = state.copyWith(
        isLoading: false,
        obras: p.obras,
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
      final p = await _repo.getWorksCatalog(
        search: state.search.isEmpty ? null : state.search,
        page: state.page + 1,
      );
      if (consulta != _consulta) return;
      state = state.copyWith(
        isLoadingMore: false,
        obras: [...state.obras, ...p.obras],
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
    if (value == state.search) return;
    state = state.copyWith(search: value);
    load();
  }
}
