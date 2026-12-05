import 'package:dio/dio.dart';

import '../../../core/network/api_error.dart';
import '../../../core/network/campo_invalido.dart';
import '../../../core/utils/storage_utils.dart';
import '../domain/pendientes_de_la_cuenta.dart';
import 'account_security_service.dart';

/// Repositorio de seguridad de cuenta: cambio de contraseña y eliminación de cuenta.
class AccountSecurityRepository {
  AccountSecurityRepository({AccountSecurityService? service})
      : _service = service ?? AccountSecurityService();

  final AccountSecurityService _service;

  Future<void> changePassword({
    required String current,
    required String nueva,
  }) async {
    final Map<String, dynamic> respuesta;
    try {
      respuesta = await _service.changePassword(current: current, nueva: nueva);
    } on DioException catch (e) {
      // La regla de clave la dice el servidor: su mensaje va en el campo.
      final clave = e.response?.statusCode == 400
          ? ApiError.fieldMessage(e.response?.data, 'new_password')
          : null;
      if (clave != null) throw CampoInvalido('new_password', clave);
      throw _parseDioError(e);
    }
    // Las demás sesiones quedaron revocadas: se guardan los tokens nuevos de esta.
    final access = respuesta['access']?.toString();
    final refresh = respuesta['refresh']?.toString();
    if (access != null && access.isNotEmpty && refresh != null && refresh.isNotEmpty) {
      await StorageUtils.saveTokens(accessToken: access, refreshToken: refresh);
    }
  }

  Future<void> deleteAccount({required String password}) async {
    try {
      await _service.deleteAccount(password: password);
    } on DioException catch (e) {
      // V-0037: lo que falta cerrar viene en una lista; la pantalla la muestra completa
      throw PendientesDeLaCuenta.de(e) ?? _parseDioError(e);
    }
  }

  String _parseDioError(DioException e) =>
      ApiError.message(e, fallback: 'Solicitud inválida.');
}
