import 'package:dio/dio.dart';

import '../../../core/network/api_error.dart';

/// La cuenta no se puede eliminar todavía (V-0037): el backend responde 409 con `code: pending_items` y la lista de lo
/// que falta cerrar (ventas o compras sin entregar, reclamos, subastas en curso), en frases para la persona.
class PendientesDeLaCuenta implements Exception {
  const PendientesDeLaCuenta(this.mensaje, this.pendientes);

  final String mensaje;
  final List<String> pendientes;

  /// El error de [e] si es el de lo pendiente; si no, `null`.
  static PendientesDeLaCuenta? de(DioException e) {
    final data = e.response?.data;
    if (data is! Map || data['code'] != 'pending_items') return null;
    final lista = data['pending'];
    return PendientesDeLaCuenta(
        ApiError.message(e), [if (lista is List) for (final p in lista) '$p']);
  }

  /// El mensaje y, debajo, cada cosa por cerrar.
  @override
  String toString() => [mensaje, for (final p in pendientes) '• $p'].join('\n');
}
