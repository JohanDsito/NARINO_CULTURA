import 'package:narino_cultura/features/profile/data/profile_repository.dart';
import 'package:narino_cultura/features/profile/domain/portfolio_item_model.dart';
import 'package:narino_cultura/features/profile/domain/profile_model.dart';
import 'package:narino_cultura/features/profile/domain/profile_state.dart';
import 'package:narino_cultura/features/profile/presentation/providers/profile_provider.dart';

/// [ProfileNotifier] con estado inicial fijo y sin llamadas de red al
/// construirse. Las cargas siguen yendo al [ProfileRepository] indicado.
class ProfileFakeNotifier extends ProfileNotifier {
  ProfileFakeNotifier(
    super.repo, {
    ProfileModel? profile,
    List<PortfolioItemModel> portfolio = const [],
    ProfileStatus status = ProfileStatus.success,
    String? errorMessage,
  }) {
    state = ProfileState(
      status: status,
      profile: profile,
      portfolio: portfolio,
      errorMessage: errorMessage,
    );
  }

  /// Cuántas veces se pidió cargar el perfil propio.
  int loadMyProfileCalls = 0;

  @override
  Future<void> loadMyProfile() async {
    loadMyProfileCalls++;
  }
}

/// Atajo para construir un [ProfileFakeNotifier] a partir de un repositorio.
ProfileFakeNotifier profileFakeNotifier(
  ProfileRepository repo, {
  ProfileModel? profile,
  List<PortfolioItemModel> portfolio = const [],
  ProfileStatus status = ProfileStatus.success,
  String? errorMessage,
}) =>
    ProfileFakeNotifier(repo,
        profile: profile,
        portfolio: portfolio,
        status: status,
        errorMessage: errorMessage);
