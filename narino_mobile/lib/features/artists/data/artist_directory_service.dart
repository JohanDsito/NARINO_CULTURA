import 'package:dio/dio.dart';

import '../../../core/constants/api_constants.dart';
import '../../../core/network/api_client.dart';

/// Una página del directorio: filas crudas, total y si hay otra página.
typedef ArtistPageRaw = ({List<dynamic> results, int count, bool hasMore});

class ArtistDirectoryService {
  Dio get _dio => ApiClient.instance.dio;

  /// `GET artists/?page=&search=`. El servidor pagina de 20 en 20.
  Future<ArtistPageRaw> getArtists({String? search, int page = 1}) async {
    final res = await _dio.get(
      ApiConstants.artists,
      queryParameters: {
        if (search != null && search.isNotEmpty) 'search': search,
        'page': page,
      },
    );
    final data = res.data;
    if (data is Map) {
      final results = data['results'];
      final lista = results is List ? results : const <dynamic>[];
      final next = data['next']?.toString() ?? '';
      return (
        results: lista,
        count: (data['count'] as num?)?.toInt() ?? lista.length,
        hasMore: next.isNotEmpty,
      );
    }
    final lista = data is List ? data : const <dynamic>[];
    return (results: lista, count: lista.length, hasMore: false);
  }
}
