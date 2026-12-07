import 'package:dio/dio.dart';

import '../../../core/constants/api_constants.dart';
import '../../../core/network/api_client.dart';
import '../../../core/network/paginado.dart';

class ArtworkService {
  Dio get _dio => ApiClient.instance.dio;

  /// Catálogo público.
  ///
  /// El backend solo filtra por `category` (id), `status`, `search` y ordena
  /// por `created_at`, `price` o `views_count`. La técnica y el rango de precio
  /// no existen como filtro en el servidor, así que cuando están activos se
  /// pide una página grande y se filtra aquí.
  Future<Map<String, dynamic>> getCatalog({
    String? search,
    String? categoria,
    String? tecnica,
    double? precioMin,
    double? precioMax,
    String ordenarPor = 'fecha',
    int page = 1,
  }) async {
    // Todos los filtros van al servidor (?technique= contiene, ?price_min=,
    // ?price_max=): así la paginación y el total son reales. Antes técnica y
    // precio se filtraban en el teléfono solo dentro de las primeras 100.
    String precio(double v) =>
        v == v.roundToDouble() ? v.toInt().toString() : v.toString();
    final queryParams = <String, dynamic>{
      'ordering': _mapOrden(ordenarPor),
      'page': page,
      if (search != null && search.isNotEmpty) 'search': search,
      if (categoria != null && categoria.isNotEmpty) 'category': categoria,
      if (tecnica != null && tecnica.trim().isNotEmpty)
        'technique': tecnica.trim(),
      if (precioMin != null) 'price_min': precio(precioMin),
      if (precioMax != null) 'price_max': precio(precioMax),
    };

    final response = await _dio.get(
      ApiConstants.artworks,
      queryParameters: queryParams,
    );
    return response.data as Map<String, dynamic>;
  }

  /// Obras disponibles para comprar (Tienda), filtradas en el servidor.
  Future<Map<String, dynamic>> getDisponibles({int pageSize = 60}) async {
    final response = await _dio.get(
      ApiConstants.artworks,
      queryParameters: {
        'status': 'DISPONIBLE',
        'ordering': '-created_at',
        'page_size': pageSize,
      },
    );
    return response.data as Map<String, dynamic>;
  }

  Future<Map<String, dynamic>> getArtworkDetail(String id) async {
    final url = ApiConstants.artworkDetail.replaceAll('{id}', id);
    final response = await _dio.get(url);
    return response.data as Map<String, dynamic>;
  }

  Future<List<dynamic>> getCategories() async {
    final response = await _dio.get(ApiConstants.artworkCategories);
    final data = response.data;
    return resultadosDe(data);
  }

  /// Todas las obras publicadas por el artista [slug] (filtrado en el
  /// servidor, siguiendo la paginación si el backend la aplica).
  Future<List<Map<String, dynamic>>> getByArtist(String slug) async {
    final results = <Map<String, dynamic>>[];
    await recorrerPaginas(_dio, ApiConstants.artworks,
        query: {'artist': slug, 'page_size': 100},
        alElemento: (obra) => (results..add(obra)).isNotEmpty);
    return results;
  }

  Future<Map<String, dynamic>> publishArtwork(FormData formData) async {
    final response = await _dio.post(
      ApiConstants.artworks,
      data: formData,
      options: Options(contentType: 'multipart/form-data'),
    );
    return response.data as Map<String, dynamic>;
  }

  Future<Map<String, dynamic>> updateArtwork(String id, FormData formData) async {
    final url = ApiConstants.artworkDetail.replaceAll('{id}', id);
    final response = await _dio.patch(
      url,
      data: formData,
      options: Options(contentType: 'multipart/form-data'),
    );
    return response.data as Map<String, dynamic>;
  }

  Future<void> deleteArtwork(String id) async {
    final url = ApiConstants.artworkDetail.replaceAll('{id}', id);
    await _dio.delete(url);
  }

  /// Pide a la IA mejorar la obra (`POST /artworks/{id}/ai-enhance/`). Solo
  /// el dueño puede hacerlo; el servidor guarda `ai_description` y `ai_tags` y
  /// los devuelve.
  Future<Map<String, dynamic>> enhanceWithAi(String id,
      {bool regenerateDescription = false}) async {
    final url = ApiConstants.artworkAiEnhance.replaceAll('{id}', id);
    final response = await _dio
        .post(url, data: {'regenerate_description': regenerateDescription});
    final data = response.data;
    return data is Map ? data.cast<String, dynamic>() : const {};
  }

  /// Usa (`accept: true`) o descarta la descripción sugerida con IA
  /// (`POST /artworks/{id}/ai-suggestion/`). Devuelve la obra actualizada.
  Future<Map<String, dynamic>> decideAiSuggestion(String id,
      {required bool accept}) async {
    final url = ApiConstants.artworkAiSuggestion.replaceAll('{id}', id);
    final response = await _dio.post(url, data: {'accept': accept});
    final data = response.data;
    return data is Map ? data.cast<String, dynamic>() : const {};
  }

  String _mapOrden(String orden) {
    switch (orden) {
      case 'precio_asc':
        return 'price';
      case 'precio_desc':
        return '-price';
      case 'relevancia':
        return '-views_count';
      default:
        return '-created_at';
    }
  }
}
