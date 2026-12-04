import 'package:dio/dio.dart';

import '../../../core/constants/api_constants.dart';
import '../../../core/network/api_client.dart';

/// Llamadas de los pagos al artista (#480).
class PayoutsService {
  Dio get _dio => ApiClient.instance.dio;

  Future<Map<String, dynamic>> getMyPayouts() async =>
      (await _dio.get(ApiConstants.myPayouts)).data as Map<String, dynamic>;

  Future<Map<String, dynamic>> getMyPayoutAccount() async =>
      (await _dio.get(ApiConstants.myPayoutAccount)).data as Map<String, dynamic>;

  Future<Map<String, dynamic>> saveMyPayoutAccount(Map<String, dynamic> datos) async =>
      (await _dio.put(ApiConstants.myPayoutAccount, data: datos)).data as Map<String, dynamic>;
}
