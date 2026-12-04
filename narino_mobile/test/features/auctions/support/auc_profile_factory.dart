import 'package:narino_cultura/features/profile/domain/profile_model.dart';

ProfileModel aucProfile({String id = 'maria-torres', String userId = 'u1'}) =>
    ProfileModel(
      id: id,
      userId: userId,
      nombreArtistico: 'María Torres',
      disciplina: 'Pintura',
      seguidores: 0,
      siguiendo: 0,
      esSeguido: false,
      esVerificado: false,
      redesSociales: const {},
      totalObras: 0,
      obrasDisponibles: 0,
    );
