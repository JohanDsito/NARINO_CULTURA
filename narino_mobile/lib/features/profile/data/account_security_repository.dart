import 'package:dio/dio.dart';

import '../../../core/network/api_error.dart';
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
    try {
      await _service.changePassword(current: current, nueva: nueva);
    } on DioException catch (e) {
      throw _parseDioError(e);
    }
  }

  Future<void> deleteAccount({required String password}) async {
    try {
      await _service.deleteAccount(password: password);
    } on DioException catch (e) {
      throw _parseDioError(e);
    }
  }

  String _parseDioError(DioException e) =>
      ApiError.message(e, fallback: 'Solicitud inválida.');
}
