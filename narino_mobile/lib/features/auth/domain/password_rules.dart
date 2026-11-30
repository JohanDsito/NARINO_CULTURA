/// Regla de clave del producto (NIST SP 800-63B): entre 8 y 128 caracteres, sin
/// reglas de composición. El cliente solo replica el largo; lo demás (claves
/// comunes, solo números, parecidas a los datos de la persona) lo dice el
/// servidor y el mensaje se muestra en el campo.
abstract final class PasswordRules {
  static const int min = 8;
  static const int max = 128;
  static const String message =
      'La contraseña debe tener entre 8 y 128 caracteres.';

  /// `true` si el largo cumple la regla.
  static bool cumple(String value) =>
      value.length >= min && value.length <= max;

  /// Validador de formularios para una clave nueva.
  static String? validate(String? value) {
    final v = value ?? '';
    if (v.isEmpty) return 'Crea una contraseña';
    return cumple(v) ? null : message;
  }
}
