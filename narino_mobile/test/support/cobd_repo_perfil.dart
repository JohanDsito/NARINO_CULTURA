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

  /// Lo que se guardó de RF41 y RF42 en cada llamada.
  final List<
      ({
        String? tipo,
        String? correo,
        String? telefono,
        List<String>? servicios,
        List<ColaboradorTaller>? colaboradores,
      })> talleresGuardados = [];

  /// Lo que se mandó de la cuenta en cada guardado (#512).
  final List<Map<String, dynamic>?> cuentasGuardadas = [];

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
    String? tipoPerfil,
    String? correoContacto,
    String? telefonoContacto,
    List<String>? servicios,
    List<ColaboradorTaller>? colaboradores,
    Map<String, dynamic>? cambiosCuenta,
  }) async {
    if (puertaGuardar != null) await puertaGuardar;
    cuentasGuardadas.add(cambiosCuenta);
    if (errorGuardar != null) throw errorGuardar!;
    disciplinasGuardadas.add(disciplina);
    talleresGuardados.add((
      tipo: tipoPerfil,
      correo: correoContacto,
      telefono: telefonoContacto,
      servicios: servicios,
      colaboradores: colaboradores,
    ));
    return perfil ?? ProfileModel.fromJson({'discipline': disciplina});
  }
}
