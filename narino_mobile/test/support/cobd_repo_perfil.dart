import 'dart:io';

import 'package:narino_cultura/features/profile/data/profile_repository.dart';
import 'package:narino_cultura/features/profile/domain/profile_model.dart';

/// Repositorio de perfil controlado por el test (solo lo que usa la pantalla
/// de bienvenida del artista).
class CobdRepoPerfil extends ProfileRepository {
  CobdRepoPerfil({this.perfil, this.errorLeer, this.errorGuardar});

  ProfileModel? perfil;
  Object? errorLeer;
  Object? errorGuardar;

  /// Si no es null, updateMyProfile espera a que se complete.
  Future<void>? puertaGuardar;
  final List<String?> disciplinasGuardadas = [];

  @override
  Future<ProfileModel?> getMyProfile() async {
    if (errorLeer != null) throw errorLeer!;
    return perfil;
  }

  @override
  Future<ProfileModel> updateMyProfile({
    String? nombreArtistico,
    String? disciplina,
    String? biografia,
    File? foto,
    Map<String, String>? redesSociales,
    String? artistId,
    String? ciudad,
  }) async {
    if (puertaGuardar != null) await puertaGuardar;
    if (errorGuardar != null) throw errorGuardar!;
    disciplinasGuardadas.add(disciplina);
    return perfil ?? ProfileModel.fromJson({'discipline': disciplina});
  }
}
