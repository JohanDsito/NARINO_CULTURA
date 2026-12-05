import 'package:dio/dio.dart';

import '../../../core/constants/api_constants.dart';
import '../../../core/network/api_client.dart';
import '../domain/legal_info.dart';

/// V-0037 (G): las versiones vigentes de los Términos y la privacidad, y su aceptación.
class LegalService {
  LegalService([this._dioInyectado]);

  final Dio? _dioInyectado;

  /// Se pide al usarlo: crear el servicio no exige el cliente de la API ya iniciado.
  Dio get _dio => _dioInyectado ?? ApiClient.instance.dio;

  /// Pública: las versiones vigentes y la comisión de hoy.
  Future<LegalInfo> info() async {
    final r = await _dio.get(ApiConstants.legal);
    return LegalInfo.fromJson(Map<String, dynamic>.from(r.data as Map));
  }

  /// Si la cuenta con la sesión iniciada debe aceptar las versiones vigentes.
  Future<bool> pendiente() async {
    final r = await _dio.get(ApiConstants.myProfile);
    return (r.data as Map)['legal_pending'] == true;
  }

  /// Acepta las dos versiones vigentes.
  Future<void> aceptar() => _dio.post(ApiConstants.meLegal, data: const {
        'accept_privacy_policy': true,
        'accept_terms': true,
      });
}
