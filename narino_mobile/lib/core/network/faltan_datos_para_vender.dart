import 'package:dio/dio.dart';

import 'api_error.dart';

/// El backend no deja crear la obra o abrir la subasta: al artista le faltan sus datos de pago o sus envíos
/// (V-0037). La respuesta (400) trae el mensaje y lo que falta (`missing`), para llevarlo a completarlo.
class FaltanDatosParaVender implements Exception {
  const FaltanDatosParaVender(this.mensaje, this.faltan);

  /// El texto del backend (`detail`).
  final String mensaje;

  /// Lo que falta, como lo nombra el backend: `payout_account`, `shipping`.
  final List<String> faltan;

  /// El error de [e] si es el de los datos para vender; si no, `null`.
  static FaltanDatosParaVender? de(DioException e) {
    final data = e.response?.data;
    final missing = data is Map ? data['missing'] : null;
    if (missing is! List || missing.isEmpty) return null;
    return FaltanDatosParaVender(ApiError.message(e), [for (final m in missing) '$m']);
  }

  /// Dónde se completa lo primero que falta (el mismo orden que la web): los datos de pago, si no los envíos.
  String get ruta => faltan.contains('payout_account') ? '/profile/payout-account' : '/profile/shipping';

  @override
  String toString() => mensaje;
}
