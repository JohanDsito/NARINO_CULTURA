import 'package:dio/dio.dart';

import '../../../core/constants/api_constants.dart';
import '../../../core/network/api_client.dart';

class AuthService {
  final Dio _dio;

  AuthService({Dio? dio}) : _dio = dio ?? ApiClient.instance.dio;

  Future<Map<String, dynamic>> login({
    required String email,
    required String password,
  }) async {
    final response = await _dio.post(
      ApiConstants.login,
      data: {'email': email, 'password': password},
      options:
          Options(extra: const {'__skipAuth': true, '__skipAuthRefresh': true}),
    );
    return response.data as Map<String, dynamic>;
  }

  Future<Map<String, dynamic>> register({
    required String firstName,
    required String lastName,
    String? phone,
    required String email,
    required String password,
    required String role,
  }) async {
    final response = await _dio.post(
      ApiConstants.register,
      data: {
        'first_name': firstName,
        'last_name': lastName,
        if (phone != null && phone.isNotEmpty) 'phone': phone,
        'email': email,
        'password': password,
        'role': role,
        // Solo se llega aquí con las dos casillas marcadas (RegisterScreen no envía sin ellas); el servidor exige la
        // de la política y guarda la versión de cada documento y la fecha (V-0037, G).
        'accept_privacy_policy': true,
        'accept_terms': true,
      },
      options:
          Options(extra: const {'__skipAuth': true, '__skipAuthRefresh': true}),
    );
    return response.data as Map<String, dynamic>;
  }
}
