import 'package:dio/dio.dart';

import '../../../core/network/api_error.dart';
import '../../profile/domain/profile_model.dart';
import 'artist_directory_service.dart';

/// Una página del directorio ya convertida a modelos.
typedef ArtistPage = ({List<ProfileModel> artists, int total, bool hasMore});

class ArtistDirectoryRepository {
  ArtistDirectoryRepository({ArtistDirectoryService? service})
      : _service = service ?? ArtistDirectoryService();

  final ArtistDirectoryService _service;

  Future<ArtistPage> getArtists({String? search, int page = 1}) async {
    try {
      final raw = await _service.getArtists(search: search, page: page);
      final artists = raw.results
          .whereType<Map>()
          .map((e) => ProfileModel.fromJson(Map<String, dynamic>.from(e)))
          .toList();
      return (artists: artists, total: raw.count, hasMore: raw.hasMore);
    } on DioException catch (e) {
      throw ApiError.message(e);
    }
  }
}
