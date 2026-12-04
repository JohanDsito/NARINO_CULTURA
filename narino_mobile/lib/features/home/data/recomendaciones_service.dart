import 'package:dio/dio.dart';

import '../../../core/constants/api_constants.dart';
import '../../../core/network/api_client.dart';
import '../domain/recomendaciones.dart';

/// Recomendaciones por reglas de obras y eventos (RF31).
class RecomendacionesService {
  Dio get _dio => ApiClient.instance.dio;

  /// [categorias]: las que la persona consultó hace poco, de la más reciente.
  Future<Recomendaciones> obtener(List<int> categorias) async {
    final res = await _dio.get(
      ApiConstants.recommendations,
      queryParameters:
          categorias.isEmpty ? null : {'categories': categorias.join(',')},
    );
    final data = res.data;
    return data is Map<String, dynamic>
        ? Recomendaciones.fromJson(data)
        : const Recomendaciones();
  }
}
