import 'package:flutter/foundation.dart';

/// Los filtros elegidos en un directorio (V-0034), con el nombre del parámetro de la API como clave:
/// `{'city': 'Pasto', 'endorsed': 'true', 'ordering': '-followers_count'}`. Nunca guarda valores vacíos, así que
/// se pueden mandar tal cual al servidor.
@immutable
class FiltrosDirectorio {
  const FiltrosDirectorio([this.valores = const {}]);

  /// El orden: se elige con los filtros pero no deja a nadie por fuera.
  static const orden = 'ordering';

  final Map<String, String> valores;

  String? operator [](String clave) => valores[clave];

  /// Una copia con [clave] cambiada; un valor nulo o vacío la quita.
  FiltrosDirectorio con(String clave, String? valor) {
    final nuevos = Map<String, String>.of(valores);
    if (valor == null || valor.isEmpty) {
      nuevos.remove(clave);
    } else {
      nuevos[clave] = valor;
    }
    return FiltrosDirectorio(Map.unmodifiable(nuevos));
  }

  /// Cuántos filtros dejan gente por fuera (el orden no cuenta).
  int get activos => valores.keys.where((clave) => clave != orden).length;

  bool get vacio => valores.isEmpty;

  @override
  bool operator ==(Object other) =>
      other is FiltrosDirectorio && mapEquals(other.valores, valores);

  @override
  int get hashCode => Object.hashAllUnordered(
      valores.entries.map((e) => Object.hash(e.key, e.value)));
}
