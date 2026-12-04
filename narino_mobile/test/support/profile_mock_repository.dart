import 'package:mocktail/mocktail.dart';
import 'package:narino_cultura/features/profile/data/profile_repository.dart';

/// Doble de [ProfileRepository] para pruebas de perfil.
class ProfileMockRepository extends Mock implements ProfileRepository {}
