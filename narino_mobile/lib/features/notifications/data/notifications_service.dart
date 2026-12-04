import 'package:dio/dio.dart';

import '../../../core/constants/api_constants.dart';
import '../../../core/network/api_client.dart';
import '../../../core/network/paginado.dart';

class NotificationsService {
  Dio get _dio => ApiClient.instance.dio;

  Future<List<dynamic>> list({bool? onlyUnread}) async {
    try {
      final qp = <String, dynamic>{};
      if (onlyUnread == true) qp['unread'] = 'true';
      final res =
          await _dio.get(ApiConstants.notifications, queryParameters: qp);
      return resultadosDe(res.data);
    } on DioException catch (e) {
      if (e.response?.statusCode == 404) return const <dynamic>[];
      rethrow;
    }
  }

  /// Número de notificaciones sin leer (`GET /notifications/unread-count/`).
  Future<int> unreadCount() async {
    final res = await _dio.get(ApiConstants.notificationsUnreadCount);
    final data = res.data;
    if (data is Map) {
      final v = data['unread'];
      if (v is int) return v;
      return int.tryParse(v?.toString() ?? '') ?? 0;
    }
    return 0;
  }

  Future<void> markRead(String id) async {
    try {
      final path = ApiConstants.notificationRead.replaceFirst('{id}', id);
      await _dio.post(path, data: {});
    } on DioException catch (e) {
      if (e.response?.statusCode == 404) return;
      rethrow;
    }
  }

  /// Registra este celular para recibir los avisos como push.
  Future<void> registrarCelular(String fid) =>
      _dio.post(ApiConstants.notificationsDevices, data: {'fid': fid, 'platform': 'android'});

  /// Deja de mandarle push a este celular (al cerrar sesión).
  Future<void> quitarCelular(String fid) =>
      _dio.delete(ApiConstants.notificationsDevices, data: {'fid': fid});

  Future<void> readAll() async {
    try {
      await _dio.post(ApiConstants.notificationsReadAll, data: {});
    } on DioException catch (e) {
      if (e.response?.statusCode == 404) return;
      rethrow;
    }
  }
}
