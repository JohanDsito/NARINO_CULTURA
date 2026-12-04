import 'package:flutter_test/flutter_test.dart';
import 'package:narino_cultura/features/auth/data/auth_repository.dart';

void main() {
  test('el mensaje de una cuenta inactiva dice que escriban al equipo', () {
    expect(AuthRepository.friendlyLoginMessage('Usuario inactivo.'),
        contains('desactivada'));
  });
}
