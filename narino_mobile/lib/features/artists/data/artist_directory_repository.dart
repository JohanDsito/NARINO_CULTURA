import 'package:dio/dio.dart';

import '../../../core/network/api_error.dart';
import '../../profile/domain/profile_model.dart';
import '../domain/opciones_filtro_artistas.dart';
import 'artist_directory_service.dart';

/// Una página del directorio ya convertida a modelos.
typedef ArtistPage = ({List<ProfileModel> artists, int total, bool hasMore});

class ArtistDirectoryRepository {
  ArtistDirectoryRepository({ArtistDirectoryService? service})
      : _service = service ?? ArtistDirectoryService();

  final ArtistDirectoryService _service;

  Future<ArtistPage> getArtists({
    String? search,
    int page = 1,
    Map<String, String> filtros = const {},
  }) async {
    try {
      final raw = await _service.getArtists(
          search: search, page: page, filtros: filtros);
      final artists = raw.results
          .whereType<Map>()
          .map((e) => ProfileModel.fromJson(Map<String, dynamic>.from(e)))
          .toList();
      return (artists: artists, total: raw.count, hasMore: raw.hasMore);
    } on DioException catch (e) {
      throw ApiError.message(e);
    }
  }

  Future<OpcionesFiltroArtistas> getFilterOptions() async {
    try {
      return OpcionesFiltroArtistas.fromJson(await _service.getFilterOptions());
    } on DioException catch (e) {
      throw ApiError.message(e);
    }
  }
}
