/// Regla del teléfono (contrato común de la web, la app y el backend): opcional; si viene, de 7 a 25 caracteres entre
/// dígitos, espacios, `+` y `-`, y con entre 7 y 15 dígitos.
const mensajeTelefono = 'Escribe un teléfono válido (7 a 15 dígitos)';

/// `null` si [valor] está vacío o es un teléfono válido; si no, [mensajeTelefono].
String? validarTelefono(String? valor) {
  final v = valor?.trim() ?? '';
  if (v.isEmpty) return null;
  final digitos = RegExp(r'\d').allMatches(v).length;
  final valido = RegExp(r'^[0-9 +\-]{7,25}$').hasMatch(v) && digitos >= 7 && digitos <= 15;
  return valido ? null : mensajeTelefono;
}
