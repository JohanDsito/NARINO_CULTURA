import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/providers/sin_estado_tras_desechar.dart';
import '../../../profile/presentation/providers/profile_provider.dart';
import '../../data/musician_repository.dart';
import '../../domain/musician_model.dart';
import 'musician_provider.dart';

final seguidosProvider = StateNotifierProvider<SeguidosNotifier, SeguidosState>(
  (ref) => SeguidosNotifier(
    ref.read(musicianRepositoryProvider),
    // Seguir a un músico también sigue su perfil de artista (V-0032): «Siguiendo» y el perfil se vuelven a pedir
    alCambiar: () => ref
      ..invalidate(myFollowingProvider)
      ..invalidate(artistProfileProvider),
  ),
);

class SeguidosNotifier extends StateNotifier<SeguidosState> with SinEstadoTrasDesechar<SeguidosState> {
  SeguidosNotifier(this._repo, {this.alCambiar}) : super(const SeguidosState());

  final MusicianRepository _repo;
  final void Function()? alCambiar;

  /// Alterna seguir/dejar de seguir (optimista). Queda lo que respondió el servidor; si falla, vuelve como estaba.
  Future<bool> alternar(MusicianModel musico) async {
    final antes = state;
    state = SeguidosState(cambios: {...state.cambios, musico.slug: !state.sigue(musico)});
    try {
      final sigue = await _repo.toggleFollow(musico.slug);
      state = SeguidosState(cambios: {...state.cambios, musico.slug: sigue});
      alCambiar?.call();
      return true;
    } catch (_) {
      state = antes;
      return false;
    }
  }

  /// Olvida los cambios de la sesión: lo que traigan los músicos del servidor vuelve a mandar. Se llama al recargar
  /// la lista y cuando otra pantalla cambió a quién sigue (seguir a un artista sigue también a su perfil de músico).
  void olvidar() => state = const SeguidosState();
}
