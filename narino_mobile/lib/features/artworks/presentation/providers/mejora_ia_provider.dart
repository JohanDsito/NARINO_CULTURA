import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/artwork_repository.dart';
import '../../domain/artwork_model.dart';
import 'artwork_provider.dart';

/// Si la IA está mejorando la descripción de la obra con ese id, o si se está
/// guardando la decisión sobre la sugerida.
final mejoraIaProvider =
    StateNotifierProvider.autoDispose.family<MejoraIaNotifier, bool, String>(
  (ref, artworkId) => MejoraIaNotifier(ref.read(artworkRepositoryProvider)),
);

class MejoraIaNotifier extends StateNotifier<bool> {
  MejoraIaNotifier(this._repo) : super(false);

  final ArtworkRepository _repo;

  /// Pide la mejora. Devuelve la obra actualizada (`obra`) o el motivo del
  /// fallo (`error`). Si ya hay una petición en curso no hace nada y devuelve
  /// `null` (quien llama no debe avisar nada).
  Future<({ArtworkModel? obra, String? error})?> mejorar(
      ArtworkModel actual) async {
    if (state) return null;
    state = true;
    try {
      return (obra: await _repo.mejorarConIa(actual), error: null);
    } catch (e) {
      return (obra: null, error: e.toString());
    } finally {
      // La pantalla puede haberse cerrado (y el árbol de providers con ella).
      if (mounted) state = false;
    }
  }

  /// Usa ([usar]) o descarta la descripción sugerida. Mismo contrato que
  /// [mejorar]: `null` si ya hay algo en curso.
  Future<({ArtworkModel? obra, String? error})?> decidir(ArtworkModel actual,
      {required bool usar}) async {
    if (state) return null;
    state = true;
    try {
      return (
        obra: await _repo.decidirSugerencia(actual, usar: usar),
        error: null
      );
    } catch (e) {
      return (obra: null, error: e.toString());
    } finally {
      if (mounted) state = false;
    }
  }
}
