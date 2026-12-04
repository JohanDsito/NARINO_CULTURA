import 'package:dio/dio.dart';

import '../../../core/constants/api_constants.dart';
import '../../../core/network/api_client.dart';

class AccountSecurityService {
  Dio get _dio => ApiClient.instance.dio;

  /// Devuelve `{detail, access, refresh}`: el servidor revoca las demás sesiones
  /// y entrega tokens nuevos para esta.
  Future<Map<String, dynamic>> changePassword({
    required String current,
    required String nueva,
  }) async {
    final r = await _dio.patch(
      ApiConstants.mePassword,
      data: {'current_password': current, 'new_password': nueva},
    );
    return r.data is Map ? (r.data as Map).cast<String, dynamic>() : const {};
  }

  Future<void> deleteAccount({required String password}) async {
    await _dio.delete(
      ApiConstants.deleteAccount,
      data: {'password': password},
    );
  }
}

