/// Lectura tolerante de números desde JSON.
///
/// Django serializa los `DecimalField` (coordenadas, precios) como texto
/// (p. ej. `"1.213611"`), así que un `as num?` directo lanza
/// `type 'String' is not a subtype of type 'num'`.
///
/// Acepta `num`, `String` numérica o `null`; cualquier otra cosa da `null`.
double? parseJsonDouble(Object? value) {
  if (value is num) return value.toDouble();
  if (value is String) return double.tryParse(value.trim());
  return null;
}

/// Igual que [parseJsonDouble] pero con valor por defecto cuando no se puede leer.
double parseJsonDoubleOr(Object? value, double fallback) =>
    parseJsonDouble(value) ?? fallback;

/// Entero tolerante: acepta `int`, cualquier `num` (se trunca) o texto numérico; si no se puede leer, [fallback].
int parseJsonInt(Object? value, [int fallback = 0]) {
  if (value is int) return value;
  if (value is num) return value.toInt();
  if (value == null) return fallback;
  return int.tryParse(value.toString()) ?? fallback;
}

/// El texto de [value] sin espacios en los extremos, o `null` si queda vacío. El backend manda `""` (no `null`) en
/// las URL de imagen que no existen: así la UI muestra el respaldo.
String? textoNoVacio(Object? value) {
  final s = value?.toString().trim();
  return (s == null || s.isEmpty) ? null : s;
}
