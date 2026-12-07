import 'package:dio/dio.dart';

import '../../../core/network/api_error.dart';
import '../../../core/network/paginado.dart';
import '../domain/musician_model.dart';
import '../domain/obra_musical_catalogo.dart';
import 'musician_service.dart';

/// Una página del directorio ya convertida a modelos.
typedef MusicianPage = ({
  List<MusicianModel> musicians,
  int total,
  bool hasMore
});

/// Una página del catálogo de música ya convertida a modelos.
typedef CatalogoMusicalPage = ({
  List<ObraMusicalCatalogo> obras,
  int total,
  bool hasMore
});

class MusicianRepository {
  MusicianRepository({MusicianService? service})
      : _service = service ?? MusicianService();

  final MusicianService _service;

  /// Una página del directorio, con el total y si hay otra página.
  Future<MusicianPage> getMusicians({
    String? search,
    Map<String, String> filtros = const {},
    int page = 1,
  }) async {
    try {
      final data = await _service.getMusicians(
        search: search,
        filtros: filtros,
        page: page,
      );
      final results = data['results'];
      final musicos = results is List
          ? results
              .whereType<Map>()
              .map((e) => MusicianModel.fromJson(e.cast<String, dynamic>()))
              .toList()
          : const <MusicianModel>[];
      // Sin `count` (respuesta sin paginar), el total es lo que llegó
      final total = data['count'];
      return (
        musicians: musicos,
        total: total is num && total > 0 ? total.toInt() : musicos.length,
        hasMore: siguienteDe(data) != null,
      );
    } on DioException catch (e) {
      throw _parseDioError(e);
    }
  }

  /// Una página del catálogo de obras musicales (la más reciente primero), con el total y si hay otra página.
  Future<CatalogoMusicalPage> getWorksCatalog(
      {String? search, int page = 1}) async {
    try {
      final data = await _service.getWorksCatalog(search: search, page: page);
      final obras = resultadosDe(data)
          .whereType<Map>()
          .map((e) => ObraMusicalCatalogo.fromJson(e.cast<String, dynamic>()))
          .toList();
      final total = data['count'];
      return (
        obras: obras,
        total: total is num && total > 0 ? total.toInt() : obras.length,
        hasMore: siguienteDe(data) != null,
      );
    } on DioException catch (e) {
      throw _parseDioError(e);
    }
  }

  Future<List<String>> getFilterCities() async {
    try {
      return await _service.getFilterCities();
    } on DioException catch (e) {
      throw _parseDioError(e);
    }
  }

  Future<MusicianModel> getMusicianDetail(String slug) async {
    try {
      final data = await _service.getMusicianDetail(slug);
      return MusicianModel.fromJson(data);
    } on DioException catch (e) {
      throw _parseDioError(e);
    }
  }

  Future<bool> toggleFollow(String slug) async {
    try {
      return await _service.toggleFollow(slug);
    } on DioException catch (e) {
      throw _parseDioError(e);
    }
  }

  Future<MusicalWorkModel> addWork(
    String slug,
    Map<String, dynamic> payload,
  ) async {
    try {
      final data = await _service.addWork(slug, payload);
      return MusicalWorkModel.fromJson(data);
    } on DioException catch (e) {
      throw _parseDioError(e);
    }
  }

  Future<MusicalWorkModel> updateWork(
    String id,
    Map<String, dynamic> payload,
  ) async {
    try {
      return MusicalWorkModel.fromJson(await _service.updateWork(id, payload));
    } on DioException catch (e) {
      throw _parseWorkError(e);
    }
  }

  Future<void> deleteWork(String id) async {
    try {
      await _service.deleteWork(id);
    } on DioException catch (e) {
      throw _parseWorkError(e);
    }
  }

  Future<void> registerWorkView(String id) async {
    try {
      await _service.registerWorkView(id);
    } on DioException catch (e) {
      throw _parseWorkError(e);
    }
  }

  Future<List<MusicalWorkModel>> getMusicianWorks(String slug) async {
    try {
      final list = await _service.getMusicianWorks(slug);
      return list
          .whereType<Map>()
          .map((e) => MusicalWorkModel.fromJson(e.cast<String, dynamic>()))
          .toList();
    } on DioException catch (e) {
      throw _parseDioError(e);
    }
  }

  Future<List<MusicianReviewModel>> getMusicianReviews(String slug) async {
    try {
      final list = await _service.getMusicianReviews(slug);
      return list
          .whereType<Map>()
          .map((e) => MusicianReviewModel.fromJson(e.cast<String, dynamic>()))
          .toList();
    } on DioException catch (e) {
      throw _parseDioError(e);
    }
  }

  Future<Set<String>> getFollowingSlugs() async {
    try {
      return (await _service.getFollowingSlugs()).toSet();
    } on DioException catch (e) {
      throw _parseDioError(e);
    }
  }

  Future<MusicianReviewModel> addReview(
      String slug, int rating, String? comment) async {
    try {
      return MusicianReviewModel.fromJson(
          await _service.addReview(slug, rating, comment));
    } on DioException catch (e) {
      throw _parseDioError(e);
    }
  }

  Future<List<MusicGenreModel>> getGenres() async {
    try {
      final list = await _service.getGenres();
      return list
          .whereType<Map>()
          .map((e) => MusicGenreModel.fromJson(e.cast<String, dynamic>()))
          .toList();
    } on DioException catch (e) {
      throw _parseDioError(e);
    }
  }

  /// Perfil de músico del usuario autenticado, o `null` si aún no tiene uno.
  Future<MusicianModel?> getMyProfile() async {
    try {
      final data = await _service.getMyProfile();
      return data == null ? null : MusicianModel.fromJson(data);
    } on DioException catch (e) {
      throw _parseDioError(e);
    }
  }

  /// Crea o actualiza el perfil de músico del usuario autenticado.
  Future<MusicianModel> saveMyProfile({
    required String artisticName,
    String? aggregationType,
    List<int>? genreIds,
    String? existingSlug,
    Map<String, String>? enlacesYContacto,
  }) async {
    try {
      final data = await _service.saveMyProfile(
        artisticName: artisticName,
        aggregationType: aggregationType,
        genreIds: genreIds,
        existingSlug: existingSlug,
        enlacesYContacto: enlacesYContacto,
      );
      return MusicianModel.fromJson(data);
    } on DioException catch (e) {
      throw _parseDioError(e);
    }
  }

  String _parseWorkError(DioException e) =>
      ApiError.message(e, byStatus: const {404: 'Obra no encontrada.'});

  String _parseDioError(DioException e) =>
      ApiError.message(e, byStatus: const {404: 'Músico no encontrado.'});
}
