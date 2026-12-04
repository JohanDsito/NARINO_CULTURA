import 'package:dio/dio.dart';

import '../../../core/constants/api_constants.dart';
import '../../../core/network/api_client.dart';

/// Llamadas de «Fotos y videos» (#70).
class PortfolioService {
  Dio get _dio => ApiClient.instance.dio;

  Future<List<dynamic>> getArtistPortfolio(String slug) async {
    final r =
        await _dio.get(ApiConstants.artistPortfolio.replaceFirst('{slug}', slug));
    return r.data as List<dynamic>;
  }

  Future<List<dynamic>> getMyPortfolio() async {
    final r = await _dio.get(ApiConstants.myPortfolio);
    return r.data as List<dynamic>;
  }

  /// Sube una foto o un video (multipart, el archivo en `file`). Un video puede tardar en subir.
  Future<Map<String, dynamic>> upload({
    required List<int> bytes,
    required String nombreArchivo,
    required String titulo,
    required String descripcion,
  }) async {
    final r = await _dio.post(
      ApiConstants.myPortfolio,
      data: FormData.fromMap({
        'title': titulo,
        'description': descripcion,
        'file': MultipartFile.fromBytes(bytes, filename: nombreArchivo),
      }),
      options: Options(
        contentType: 'multipart/form-data',
        sendTimeout: const Duration(minutes: 3),
      ),
    );
    return r.data as Map<String, dynamic>;
  }

  Future<Map<String, dynamic>> update(
      String id, {required String titulo, required String descripcion}) async {
    final r = await _dio.patch(
      ApiConstants.myPortfolioItem.replaceFirst('{id}', id),
      data: {'title': titulo, 'description': descripcion},
    );
    return r.data as Map<String, dynamic>;
  }

  Future<void> delete(String id) async {
    await _dio.delete(ApiConstants.myPortfolioItem.replaceFirst('{id}', id));
  }

  /// Guarda el orden nuevo: todos los ids, cada uno una vez.
  Future<List<dynamic>> reorder(List<String> ids) async {
    final r = await _dio.post(ApiConstants.myPortfolioReorder, data: {'ids': ids});
    return r.data as List<dynamic>;
  }
}
