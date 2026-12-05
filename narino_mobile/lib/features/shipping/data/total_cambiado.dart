import 'package:dio/dio.dart';

import '../../../core/utils/centavos.dart';

/// El total cambió desde la cotización (409): el servidor dice el nuevo y no cobra nada hasta que la persona lo vea.
class TotalCambiado implements Exception {
  const TotalCambiado(this.total);

  /// En centavos.
  final int total;

  @override
  String toString() => 'El total cambió a ${copDe(total)}.';
}

/// Lanza [TotalCambiado] si [e] es el 409 del checkout o de la entrega con el total nuevo.
void lanzarSiCambioElTotal(DioException e) {
  final datos = e.response?.data;
  if (e.response?.statusCode == 409 && datos is Map && datos['total'] is String) {
    throw TotalCambiado(centavos(datos['total']));
  }
}
