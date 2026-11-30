import 'package:dio/dio.dart';

import '../../../core/constants/api_constants.dart';
import '../../../core/network/api_client.dart';

class MusicianService {
  Dio get _dio => ApiClient.instance.dio;

  Future<Map<String, dynamic>> getMusicians({
    String? search,
    String? genre,
    String? city,
    String? aggregationType,
    int page = 1,
  }) async {
    final params = <String, dynamic>{
      if (search != null && search.isNotEmpty) 'search': search,
      if (genre != null && genre.isNotEmpty) 'genre': genre,
      if (city != null && city.isNotEmpty) 'city': city,
      if (aggregationType != null && aggregationType.isNotEmpty)
        'aggregation_type': aggregationType,
      'page': page,
    };
    final res = await _dio.get(ApiConstants.musicians, queryParameters: params);
    final data = res.data;
    if (data is Map<String, dynamic>) return data;
    return {'results': data is List ? data : [], 'count': 0};
  }

  Future<Map<String, dynamic>> getMusicianDetail(String slug) async {
    final path =
        ApiConstants.musicianDetail.replaceAll('{slug}', slug);
    final res = await _dio.get(path);
    return res.data as Map<String, dynamic>;
  }

  Future<bool> toggleFollow(String slug) async {
    final path = ApiConstants.musicianFollow.replaceAll('{slug}', slug);
    final res = await _dio.post(path);
    final data = res.data;
    if (data is Map) {
      return data['is_following'] as bool? ??
          data['following'] as bool? ??
          false;
    }
    return false;
  }

  Future<Map<String, dynamic>> addWork(
    String slug,
    Map<String, dynamic> payload,
  ) async {
    final path = ApiConstants.musicianAddWork.replaceAll('{slug}', slug);
    final res = await _dio.post(path, data: payload);
    return (res.data as Map).cast<String, dynamic>();
  }

  /// Edita una obra musical propia (`PATCH musicians/works/{id}/`).
  Future<Map<String, dynamic>> updateWork(
    String id,
    Map<String, dynamic> payload,
  ) async {
    final path = ApiConstants.musicianWorkDetail.replaceAll('{id}', id);
    final res = await _dio.patch(path, data: payload);
    return (res.data as Map).cast<String, dynamic>();
  }

  /// Borra una obra musical propia (`DELETE musicians/works/{id}/`).
  Future<void> deleteWork(String id) async {
    await _dio.delete(ApiConstants.musicianWorkDetail.replaceAll('{id}', id));
  }

  Future<List<dynamic>> getMusicianWorks(String slug) async {
    final path = ApiConstants.musicianWorks.replaceAll('{slug}', slug);
    final res = await _dio.get(path);
    final data = res.data;
    if (data is List) return data;
    if (data is Map && data['results'] is List) return data['results'] as List;
    return const [];
  }

  Future<List<dynamic>> getMusicianReviews(String slug) async {
    final path = ApiConstants.musicianReviews.replaceAll('{slug}', slug);
    final res = await _dio.get(path);
    final data = res.data;
    if (data is List) return data;
    if (data is Map && data['results'] is List) return data['results'] as List;
    return const [];
  }

  /// Slugs de los músicos que sigue el usuario (`musicians/following/`).
  /// Existe en producción aunque los serializers aún no traen `is_following`.
  Future<List<String>> getFollowingSlugs() async {
    final res = await _dio.get(ApiConstants.musiciansFollowing);
    final data = res.data;
    final raw = data is List
        ? data
        : (data is Map ? (data['results'] as List? ?? const []) : const []);
    return raw
        .whereType<Map>()
        .map((e) => e['slug']?.toString() ?? '')
        .where((s) => s.isNotEmpty)
        .toList();
  }

  /// Publica una reseña (1–5 estrellas). Una por persona y músico.
  Future<Map<String, dynamic>> addReview(
      String slug, int rating, String? comment) async {
    final path = ApiConstants.musicianReviews.replaceAll('{slug}', slug);
    final res = await _dio.post(path, data: {
      'rating': rating,
      if (comment != null && comment.trim().isNotEmpty) 'comment': comment.trim(),
    });
    return (res.data as Map).cast<String, dynamic>();
  }

  Future<List<dynamic>> getGenres() async {
    final res = await _dio.get(ApiConstants.musicianGenres);
    final data = res.data;
    if (data is List) return data;
    if (data is Map && data['results'] is List) return data['results'] as List;
    return const [];
  }

  /// Perfil de músico del usuario autenticado, o `null` si aún no tiene uno.
  Future<Map<String, dynamic>?> getMyProfile() async {
    try {
      final res = await _dio.get(ApiConstants.musicianMe);
      return (res.data as Map).cast<String, dynamic>();
    } on DioException catch (e) {
      if (e.response?.statusCode == 404) return null;
      rethrow;
    }
  }

  /// Crea (si [existingSlug] es nulo) o actualiza el perfil de músico del
  /// usuario autenticado.
  Future<Map<String, dynamic>> saveMyProfile({
    required String artisticName,
    String? aggregationType,
    List<int>? genreIds,
    String? existingSlug,
  }) async {
    final payload = <String, dynamic>{
      'artistic_name': artisticName,
      if (aggregationType != null) 'aggregation_type': aggregationType,
      if (genreIds != null && genreIds.isNotEmpty) 'genre_ids': genreIds,
    };

    final Response res;
    if (existingSlug != null && existingSlug.isNotEmpty) {
      res = await _dio.patch(
        ApiConstants.musicianDetail.replaceAll('{slug}', existingSlug),
        data: payload,
      );
    } else {
      res = await _dio.post(ApiConstants.musicians, data: payload);
    }
    return (res.data as Map).cast<String, dynamic>();
  }
}
