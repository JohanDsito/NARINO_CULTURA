// herramienta de diseño: «Editar perfil» de un comprador y de un gestor cultural (#518), en tema claro.
import 'package:flutter_test/flutter_test.dart';
import 'package:narino_cultura/core/providers/user_role_provider.dart';
import 'package:narino_cultura/features/profile/domain/profile_model.dart';
import 'package:narino_cultura/features/profile/domain/profile_state.dart';
import 'package:narino_cultura/features/profile/presentation/providers/profile_provider.dart';
import 'package:narino_cultura/features/profile/presentation/screens/edit_profile_screen.dart';

import '../support/test_helpers.dart';
import 'preview_support.dart';

ProfileModel _perfil(String nombre, ContactoCuenta cuenta) => ProfileModel(
      id: 'cuenta',
      userId: '7',
      nombreArtistico: nombre,
      disciplina: '',
      seguidores: 0,
      siguiendo: 0,
      esSeguido: false,
      esVerificado: true,
      redesSociales: const {},
      totalObras: 0,
      obrasDisponibles: 0,
      cuenta: cuenta,
    );

class _Notifier extends NoOpProfileNotifier {
  _Notifier(ProfileModel perfil) {
    state = ProfileState(status: ProfileStatus.success, profile: perfil);
  }
}

void main() {
  setUpAll(loadPreviewFonts);

  final casos = {
    'comprador': _perfil('Andrés', const ContactoCuenta(apellido: 'Rosero', telefono: '300 123 4567')),
    'gestor': _perfil(
      'Lucía',
      const ContactoCuenta(
        apellido: 'Paz',
        telefono: '312 000 0000',
        enlaces: {'instagram': 'https://instagram.com/gestora.pasto'},
        publico: true,
      ),
    ),
  };
  for (final e in casos.entries) {
    testWidgets('editar_perfil_${e.key}', (t) async {
      await capture(t,
          name: 'editar_perfil_${e.key}',
          dark: false,
          height: e.key == 'gestor' ? 1500 : 900,
          overrides: [
            myProfileProvider.overrideWith((_) => _Notifier(e.value)),
            currentUserRoleProvider.overrideWith((ref) async => e.key),
          ],
          home: const EditProfileScreen());
    });
  }
}
