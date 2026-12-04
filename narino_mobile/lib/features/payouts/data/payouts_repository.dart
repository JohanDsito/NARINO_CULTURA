import 'package:dio/dio.dart';

import '../../../core/network/api_error.dart';
import '../domain/datos_de_pago_model.dart';
import '../domain/mis_pagos_model.dart';
import 'payouts_service.dart';

/// Pagos al artista: convierte las respuestas en modelos y los errores en mensajes para la persona.
class PayoutsRepository {
  PayoutsRepository({PayoutsService? service}) : _service = service ?? PayoutsService();

  final PayoutsService _service;

  Future<T> _llamar<T>(Future<T> Function() llamada) async {
    try {
      return await llamada();
    } on DioException catch (e) {
      throw ApiError.message(e, byStatus: const {401: 'Inicia sesión para continuar.'});
    }
  }

  Future<MisPagosModel> getMisPagos() =>
      _llamar(() async => MisPagosModel.fromJson(await _service.getMyPayouts()));

  /// Los datos de pago del artista, o `null` si todavía no los registra (el backend responde 404).
  Future<DatosDePagoModel?> getDatosDePago() => _llamar(() async {
        try {
          return DatosDePagoModel.fromJson(await _service.getMyPayoutAccount());
        } on DioException catch (e) {
          if (e.response?.statusCode == 404) return null;
          rethrow;
        }
      });

  Future<DatosDePagoModel> guardarDatosDePago(DatosDePagoModel datos) => _llamar(
      () async => DatosDePagoModel.fromJson(await _service.saveMyPayoutAccount(datos.toJson())));
}
