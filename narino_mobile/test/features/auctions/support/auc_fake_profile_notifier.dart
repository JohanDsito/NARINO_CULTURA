import 'package:narino_cultura/features/profile/data/profile_repository.dart';
import 'package:narino_cultura/features/profile/domain/profile_model.dart';
import 'package:narino_cultura/features/profile/domain/profile_state.dart';
import 'package:narino_cultura/features/profile/presentation/providers/profile_provider.dart';

/// Notifier de perfil con el perfil ya cargado (o ninguno) y sin red.
class AucFakeProfileNotifier extends ProfileNotifier {
  AucFakeProfileNotifier(ProfileModel? profile) : super(ProfileRepository()) {
    state = ProfileState(profile: profile);
  }

  @override
  Future<void> loadMyProfile() async {}
}
