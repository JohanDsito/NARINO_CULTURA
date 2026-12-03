import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/profile_repository.dart';
import '../../domain/profile_model.dart';
import '../../domain/profile_state.dart';
import '../../../../core/providers/sin_estado_tras_desechar.dart';

final profileRepositoryProvider = Provider<ProfileRepository>((ref) {
  return ProfileRepository();
});

final profileProvider = StateNotifierProvider<ProfileNotifier, ProfileState>(
  (ref) => ProfileNotifier(ref.read(profileRepositoryProvider)),
);

final myProfileProvider = profileProvider;

final publicProfileProvider = FutureProvider.family<ProfileModel, String>(
  (ref, id) => ref.read(profileRepositoryProvider).getProfileById(id),
);

final artistProfileProvider = publicProfileProvider;

final myFollowingProvider = FutureProvider<List<ProfileModel>>((ref) async {
  return ref.read(profileRepositoryProvider).getMyFollowing();
});

final followingProvider = myFollowingProvider;

class ProfileNotifier extends StateNotifier<ProfileState>
    with SinEstadoTrasDesechar<ProfileState> {
  ProfileNotifier(this._repo) : super(const ProfileState());

  final ProfileRepository _repo;

  Future<void> loadMyProfile() async {
    state = state.copyWith(status: ProfileStatus.loading, clearError: true);
    try {
      final profile = await _repo.getMyProfile();
      state = state.copyWith(status: ProfileStatus.success, profile: profile);
    } catch (e) {
      state = state.copyWith(
          status: ProfileStatus.error, errorMessage: e.toString());
    }
  }

  Future<ProfileModel?> updateMyProfile({
    String? nombreArtistico,
    String? disciplina,
    String? biografia,
    File? foto,
    Map<String, String>? redesSociales,
    String? artistId,
    String? ciudad,
    String? tipoPerfil,
    String? correoContacto,
    String? telefonoContacto,
    List<String>? servicios,
    List<ColaboradorTaller>? colaboradores,
    Map<String, dynamic>? cambiosCuenta,
  }) async {
    state = state.copyWith(isSaving: true, clearError: true);
    try {
      final saved = await _repo.updateMyProfile(
        nombreArtistico: nombreArtistico,
        disciplina: disciplina,
        biografia: biografia,
        foto: foto,
        redesSociales: redesSociales,
        artistId: artistId,
        ciudad: ciudad,
        tipoPerfil: tipoPerfil,
        correoContacto: correoContacto,
        telefonoContacto: telefonoContacto,
        servicios: servicios,
        colaboradores: colaboradores,
        cambiosCuenta: cambiosCuenta,
      );
      state = state.copyWith(
        profile: saved,
        isSaving: false,
        // Incrementar versión de foto para que los widgets que muestran el
        // avatar usen un key distinto y no muestren la imagen cacheada.
        photoVersion: foto != null ? state.photoVersion + 1 : null,
      );
      return saved;
    } catch (e) {
      state = state.copyWith(isSaving: false, errorMessage: e.toString());
      return null;
    }
  }

  Future<bool> updateProfile({
    required String nombreArtistico,
    required String disciplina,
    String? biografia,
    File? foto,
    Map<String, String>? redesSociales,
    String? artistId,
    String? ciudad,
    String? tipoPerfil,
    String? correoContacto,
    String? telefonoContacto,
    List<String>? servicios,
    List<ColaboradorTaller>? colaboradores,
    Map<String, dynamic>? cambiosCuenta,
  }) async {
    final saved = await updateMyProfile(
      nombreArtistico: nombreArtistico,
      disciplina: disciplina,
      biografia: biografia,
      foto: foto,
      redesSociales: redesSociales,
      artistId: artistId,
      ciudad: ciudad,
      tipoPerfil: tipoPerfil,
      correoContacto: correoContacto,
      telefonoContacto: telefonoContacto,
      servicios: servicios,
      colaboradores: colaboradores,
      cambiosCuenta: cambiosCuenta,
    );
    return saved != null;
  }

  Future<ProfileModel?> followArtist(String profileId) async {
    state = state.copyWith(isSaving: true, clearError: true);
    try {
      final updated = await _repo.followArtist(profileId);
      state = state.copyWith(isSaving: false);
      return updated;
    } catch (e) {
      state = state.copyWith(isSaving: false, errorMessage: e.toString());
      return null;
    }
  }

  Future<ProfileModel?> unfollowArtist(String profileId) async {
    state = state.copyWith(isSaving: true, clearError: true);
    try {
      final updated = await _repo.unfollowArtist(profileId);
      state = state.copyWith(isSaving: false);
      return updated;
    } catch (e) {
      state = state.copyWith(isSaving: false, errorMessage: e.toString());
      return null;
    }
  }

  /// Limpia el perfil cacheado. Debe llamarse al cerrar sesión para que la
  /// próxima cuenta que inicie sesión no vea datos de la cuenta anterior.
  void reset() {
    state = const ProfileState();
  }
}
