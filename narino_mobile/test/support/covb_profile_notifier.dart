// Perfil con estado fijo; `loadMyProfile` aplica [alCargar] si se indica.
import 'package:narino_cultura/features/profile/data/profile_repository.dart';
import 'package:narino_cultura/features/profile/domain/profile_model.dart';
import 'package:narino_cultura/features/profile/domain/profile_state.dart';
import 'package:narino_cultura/features/profile/presentation/providers/profile_provider.dart';

ProfileModel covbPerfil({String id = 'ana-diaz'}) => ProfileModel(
      id: id,
      userId: 'u1',
      nombreArtistico: 'Ana Díaz',
      disciplina: 'Pintura',
      seguidores: 0,
      siguiendo: 0,
      esSeguido: false,
      esVerificado: false,
      redesSociales: const {},
      totalObras: 0,
      obrasDisponibles: 0,
    );

class CovbProfileNotifier extends ProfileNotifier {
  CovbProfileNotifier(
      {ProfileState inicial = const ProfileState(), this.alCargar})
      : super(ProfileRepository()) {
    state = inicial;
  }

  /// Perfil que queda tras llamar a `loadMyProfile` (nulo = no cambia nada).
  final ProfileModel? alCargar;
  int cargas = 0;

  @override
  Future<void> loadMyProfile() async {
    cargas++;
    if (alCargar != null) {
      state = state.copyWith(status: ProfileStatus.success, profile: alCargar);
    }
  }
}
