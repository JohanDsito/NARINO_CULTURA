import 'package:flutter_test/flutter_test.dart';
import 'package:narino_cultura/features/auth/domain/password_rules.dart';

void main() {
  test('la regla es de 8 a 128 caracteres, sin reglas de composición', () {
    expect(PasswordRules.min, 8);
    expect(PasswordRules.max, 128);
    expect(PasswordRules.message,
        'La contraseña debe tener entre 8 y 128 caracteres.');
    expect(PasswordRules.cumple('a' * 7), isFalse);
    expect(PasswordRules.cumple('a' * 8), isTrue);
    expect(PasswordRules.cumple('abcdefgh'), isTrue);
    expect(PasswordRules.cumple('a' * 128), isTrue);
    expect(PasswordRules.cumple('a' * 129), isFalse);
  });

  test('validate pide la clave y luego el largo', () {
    expect(PasswordRules.validate(null), 'Crea una contraseña');
    expect(PasswordRules.validate(''), 'Crea una contraseña');
    expect(PasswordRules.validate('corta'), PasswordRules.message);
    expect(PasswordRules.validate('a' * 129), PasswordRules.message);
    expect(PasswordRules.validate('12345678'), isNull);
  });
}
