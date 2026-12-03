import 'package:dio/dio.dart';

import '../../../core/constants/api_constants.dart';
import '../../../core/network/api_client.dart';
import '../../../core/network/paginado.dart';

/// Una página del directorio: filas crudas, total y si hay otra página.
typedef ArtistPageRaw = ({List<dynamic> results, int count, bool hasMore});

class ArtistDirectoryService {
  Dio get _dio => ApiClient.instance.dio;

  /// `GET artists/?page=&search=` y los [filtros] del directorio (V-0034). El servidor pagina de 20 en 20.
  Future<ArtistPageRaw> getArtists({
    String? search,
    int page = 1,
    Map<String, String> filtros = const {},
  }) async {
    final res = await _dio.get(
      ApiConstants.artists,
      queryParameters: {
        if (search != null && search.isNotEmpty) 'search': search,
        ...filtros,
        'page': page,
      },
    );
    final data = res.data;
    if (data is Map) {
      final lista = resultadosDe(data);
      return (
        results: lista,
        count: (data['count'] as num?)?.toInt() ?? lista.length,
        hasMore: siguienteDe(data) != null,
      );
    }
    final lista = data is List ? data : const <dynamic>[];
    return (results: lista, count: lista.length, hasMore: false);
  }

  /// Disciplinas, ciudades y oficios de los artistas públicos, para los filtros (V-0034).
  Future<Map<String, dynamic>> getFilterOptions() async {
    final res = await _dio.get(ApiConstants.artistFilterOptions);
    final data = res.data;
    return data is Map ? Map<String, dynamic>.from(data) : const {};
  }
}
