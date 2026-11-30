import 'dart:convert';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';

/// Categorías de obra que la persona consultó hace poco (RF31). Se guardan solo
/// en el teléfono y se mandan a las recomendaciones: el servidor no guarda lo
/// que cada persona mira, como dice la política de privacidad.
class CategoriasRecientes {
  const CategoriasRecientes([this._storage = const FlutterSecureStorage()]);

  static const clave = 'nc_categorias_recientes';
  static const maximo = 5;

  final FlutterSecureStorage _storage;

  /// De la más reciente a la más antigua. Un valor dañado da una lista vacía.
  Future<List<int>> leer() async {
    try {
      final raw = await _storage.read(key: clave);
      final decoded = raw == null ? const [] : jsonDecode(raw);
      if (decoded is! List) return const [];
      return decoded.whereType<int>().take(maximo).toList();
    } catch (_) {
      return const [];
    }
  }

  /// La categoría va primero, sin repetir y con un máximo de [maximo]. Ignora
  /// lo que no es una categoría; si el almacenamiento falla, no pasa nada.
  Future<void> recordar(Object? id) async {
    final valor = id is int ? id : int.tryParse('${id ?? ''}');
    if (valor == null) return;
    final lista = [valor, ...(await leer()).where((c) => c != valor)]
        .take(maximo)
        .toList();
    try {
      await _storage.write(key: clave, value: jsonEncode(lista));
    } catch (_) {
      // Sin almacenamiento las recomendaciones siguen funcionando, sin esta pista.
    }
  }
}
