import 'package:dio/dio.dart';

import '../../../core/constants/api_constants.dart';
import '../../../core/network/api_client.dart';

class AccountSecurityService {
  Dio get _dio => ApiClient.instance.dio;

  Future<void> changePassword({
    required String current,
    required String nueva,
  }) async {
    await _dio.patch(
      ApiConstants.mePassword,
      data: {'current_password': current, 'new_password': nueva},
    );
  }

  Future<void> deleteAccount({required String password}) async {
    await _dio.delete(
      ApiConstants.deleteAccount,
      data: {'password': password},
    );
  }
}

