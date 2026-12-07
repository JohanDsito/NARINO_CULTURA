import 'package:narino_cultura/features/musicians/data/musician_repository.dart';
import 'package:narino_cultura/features/musicians/domain/musician_model.dart';
import 'package:narino_cultura/features/musicians/domain/obra_musical_catalogo.dart';

/// Músico de prueba; cualquier campo se puede cambiar.
MusicianModel cobdMusico({
  String slug = 'los-andinos',
  String name = 'Los Andinos',
  String? bio,
  String? city = 'Pasto',
  String? photoUrl,
  String? coverUrl,
  List<String> genres = const ['Andina'],
  String? aggregation = 'BANDA',
  bool isFollowing = false,
  int followers = 10,
  double rating = 4.5,
  int reviews = 3,
  bool verified = false,
}) =>
    MusicianModel(
      slug: slug,
      name: name,
      bio: bio,
      city: city,
      photoUrl: photoUrl,
      coverUrl: coverUrl,
      genres: genres,
      aggregationType: aggregation,
      isFollowing: isFollowing,
      followersCount: followers,
      averageRating: rating,
      reviewsCount: reviews,
      isVerified: verified,
    );

/// Obra musical de prueba.
MusicalWorkModel cobdObra({
  String id = 'w1',
  String title = 'Canción del Galeras',
  String? description,
  String? audioUrl,
  String? coverUrl,
  int? year,
  String? workType,
  String? youtube,
  String? soundcloud,
  String? spotify,
  int? duration,
}) =>
    MusicalWorkModel(
      id: id,
      title: title,
      description: description,
      audioUrl: audioUrl,
      coverUrl: coverUrl,
      year: year,
      createdAt: DateTime(2025, 1, 1),
      workType: workType,
      youtubeUrl: youtube,
      soundcloudEmbed: soundcloud,
      spotifyTrackUrl: spotify,
      durationSeconds: duration,
    );

/// Obra del catálogo de música de prueba.
ObraMusicalCatalogo cobdObraCatalogo({
  String id = 'w1',
  String title = 'Canción del Galeras',
  String musico = 'Banda del Galeras',
  String slug = 'banda-del-galeras',
  String? foto,
}) =>
    ObraMusicalCatalogo(
      obra: cobdObra(id: id, title: title),
      musicianName: musico,
      musicianSlug: slug,
      musicianImageUrl: foto,
    );

/// Reseña de prueba.
MusicianReviewModel cobdResena({
  String id = 'r1',
  String autor = 'Luis',
  int rating = 5,
  String? comentario = 'Muy bueno',
}) =>
    MusicianReviewModel(
      id: id,
      reviewerName: autor,
      rating: rating,
      comment: comentario,
      createdAt: DateTime(2025, 2, 1),
    );

/// Repositorio de músicos controlado por el test.
class CobdRepoMusicos extends MusicianRepository {
  CobdRepoMusicos({
    this.musicos = const [],
    this.obras = const [],
    this.resenas = const [],
    this.generos = const [],
    this.siguiendo = const {},
    this.detalle,
  });

  List<MusicianModel> musicos;
  List<MusicalWorkModel> obras;
  List<MusicianReviewModel> resenas;
  List<MusicGenreModel> generos;
  Set<String> siguiendo;
  MusicianModel? detalle;
  Future<void>? puerta;
  MusicianModel? miPerfil;

  /// Si no es null, toda llamada lanza esto.
  Object? error;
  Object? errorSeguir;
  Object? errorResena;
  Object? errorObra;
  Object? errorEditarObra;
  Object? errorBorrarObra;
  Object? errorGuardarPerfil;
  Object? errorGeneros;

  /// Si no es null, getGenres espera a que se complete.
  Future<void>? puertaGeneros;

  /// Si no es null, addReview espera a que se complete.
  Future<void>? puertaResena;

  /// Si no es null, getMyProfile espera a que se complete.
  Future<void>? puertaMiPerfil;
  Object? errorMiPerfil;

  /// Cada petición del directorio: `search`, `filtros` y `page`.
  final List<Map<String, Object?>> consultas = [];

  /// Si no es null, la página n del directorio es `paginas[n - 1]` (y hay más mientras queden).
  List<List<MusicianModel>>? paginas;

  /// El total que dice el servidor; si es null, lo que se devuelve.
  int? total;

  /// Ciudades para el filtro del directorio (V-0034).
  List<String> ciudades = const [];
  Object? errorCiudades;
  final List<String> seguidos = [];
  final List<({String slug, int rating, String? comment})> resenasEnviadas = [];
  final List<Map<String, dynamic>> obrasEnviadas = [];
  final List<Map<String, dynamic>> obrasEditadas = [];
  final List<String> obrasBorradas = [];

  /// Vistas registradas, y el error con que falla registrarlas (null = funciona).
  final List<String> vistas = [];
  Object? errorVista;
  final List<Map<String, Object?>> perfilesGuardados = [];

  @override
  Future<MusicianPage> getMusicians({
    String? search,
    Map<String, String> filtros = const {},
    int page = 1,
  }) async {
    consultas.add({'search': search, 'filtros': filtros, 'page': page});
    if (puerta != null) await puerta;
    if (error != null) throw error!;
    final lista = paginas == null ? musicos : paginas![page - 1];
    return (
      musicians: lista,
      total: total ?? lista.length,
      hasMore: paginas != null && page < paginas!.length,
    );
  }

  /// Catálogo de música: la página n es `paginasCatalogo[n - 1]` (y hay más mientras queden).
  List<List<ObraMusicalCatalogo>> paginasCatalogo = const [[]];

  /// El total que dice el servidor; si es null, lo que se devuelve.
  int? totalCatalogo;
  Object? errorCatalogo;

  /// Si no es null, getWorksCatalog espera a que se complete.
  Future<void>? puertaCatalogo;

  /// Cada petición del catálogo de música: `search` y `page`.
  final List<Map<String, Object?>> consultasCatalogo = [];

  @override
  Future<CatalogoMusicalPage> getWorksCatalog(
      {String? search, int page = 1}) async {
    consultasCatalogo.add({'search': search, 'page': page});
    // Como un servidor: responde con lo que había al recibir la petición, aunque la respuesta tarde
    final paginas = paginasCatalogo;
    final error = errorCatalogo;
    final puerta = puertaCatalogo;
    if (puerta != null) await puerta;
    if (error != null) throw error;
    final lista = paginas[page - 1];
    return (
      obras: lista,
      total: totalCatalogo ?? lista.length,
      hasMore: page < paginas.length,
    );
  }

  @override
  Future<List<String>> getFilterCities() async {
    if (errorCiudades != null) throw errorCiudades!;
    return ciudades;
  }

  @override
  Future<MusicianModel> getMusicianDetail(String slug) async {
    if (error != null) throw error!;
    return detalle ?? musicos.firstWhere((m) => m.slug == slug);
  }

  @override
  Future<bool> toggleFollow(String slug) async {
    if (errorSeguir != null) throw errorSeguir!;
    seguidos.add(slug);
    // Como el servidor: alterna y responde cómo quedó
    final antes = _sigueAhora[slug] ??
        (siguiendo.contains(slug) ||
            musicos.any((m) => m.slug == slug && m.isFollowing));
    return _sigueAhora[slug] = !antes;
  }

  final _sigueAhora = <String, bool>{};

  @override
  Future<MusicalWorkModel> addWork(
      String slug, Map<String, dynamic> payload) async {
    if (errorObra != null) throw errorObra!;
    obrasEnviadas.add({'slug': slug, ...payload});
    return cobdObra(title: payload['title'] as String);
  }

  @override
  Future<MusicalWorkModel> updateWork(
      String id, Map<String, dynamic> payload) async {
    if (errorEditarObra != null) throw errorEditarObra!;
    obrasEditadas.add({'id': id, ...payload});
    return cobdObra(id: id, title: payload['title'] as String);
  }

  @override
  Future<void> registerWorkView(String id) async {
    vistas.add(id);
    if (errorVista != null) throw errorVista!;
  }

  @override
  Future<void> deleteWork(String id) async {
    if (errorBorrarObra != null) throw errorBorrarObra!;
    obrasBorradas.add(id);
    obras = [
      for (final o in obras)
        if (o.id != id) o
    ];
  }

  @override
  Future<List<MusicalWorkModel>> getMusicianWorks(String slug) async {
    if (error != null) throw error!;
    return obras;
  }

  @override
  Future<List<MusicianReviewModel>> getMusicianReviews(String slug) async {
    if (error != null) throw error!;
    return resenas;
  }

  @override
  Future<Set<String>> getFollowingSlugs() async {
    if (error != null) throw error!;
    return siguiendo;
  }

  @override
  Future<MusicianReviewModel> addReview(
      String slug, int rating, String? comment) async {
    if (puertaResena != null) await puertaResena;
    if (errorResena != null) throw errorResena!;
    resenasEnviadas.add((slug: slug, rating: rating, comment: comment));
    return cobdResena(rating: rating, comentario: comment);
  }

  @override
  Future<List<MusicGenreModel>> getGenres() async {
    if (puertaGeneros != null) await puertaGeneros;
    if (errorGeneros != null) throw errorGeneros!;
    return generos;
  }

  @override
  Future<MusicianModel?> getMyProfile() async {
    if (puertaMiPerfil != null) await puertaMiPerfil;
    if (errorMiPerfil != null) throw errorMiPerfil!;
    return miPerfil;
  }

  @override
  Future<MusicianModel> saveMyProfile({
    required String artisticName,
    String? aggregationType,
    List<int>? genreIds,
    String? existingSlug,
    Map<String, String>? enlacesYContacto,
  }) async {
    if (errorGuardarPerfil != null) throw errorGuardarPerfil!;
    perfilesGuardados.add({
      'nombre': artisticName,
      'agrupacion': aggregationType,
      'generos': genreIds,
      'slug': existingSlug,
      if (enlacesYContacto != null) 'contacto': enlacesYContacto,
    });
    return cobdMusico(name: artisticName);
  }
}
