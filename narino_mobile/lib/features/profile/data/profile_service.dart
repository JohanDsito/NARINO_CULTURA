import 'dart:io';

import 'package:dio/dio.dart';

import '../../../core/constants/api_constants.dart';
import '../../../core/network/api_client.dart';
import '../domain/colaborador_taller.dart';
import '../../../core/network/paginado.dart';

class ProfileService {
  ProfileService({Dio? dio}) : _dio = dio ?? ApiClient.instance.dio;

  final Dio _dio;

  // ─── Helpers ─────────────────────────────────────────────────────────────────

  /// True si el string parece un slug (no un UUID).
  bool _looksLikeSlug(String? s) {
    if (s == null || s.isEmpty) return false;
    final uuid = RegExp(
      r'^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$',
      caseSensitive: false,
    );
    return !uuid.hasMatch(s);
  }

  /// Obras propias del artista autenticado (`?mine=true`): devuelve el total
  /// y, si hay al menos una, el slug del artista. Una sola petición.
  Future<({int count, String? slug})> _myArtworksSummary() async {
    final res = await _dio.get(
      ApiConstants.artworks,
      queryParameters: {'mine': 'true', 'page_size': 1},
    );
    final data = res.data;
    if (data is! Map) return (count: 0, slug: null);
    final results = resultadosDe(data);
    final count = data['count'] is int ? data['count'] as int : results.length;
    final slug = results.isNotEmpty && results.first is Map
        ? (results.first as Map)['artist_slug']?.toString()
        : null;
    return (count: count, slug: slug);
  }

  /// Slug del perfil propio: `/artists/me/` y, si no existe, la lista.
  Future<String?> _mySlug(String? userId) async {
    try {
      final r = await _dio.get(ApiConstants.artistMe);
      final slug = (r.data as Map)['slug']?.toString();
      if (slug != null && slug.isNotEmpty) return slug;
    } catch (_) {}
    return _fetchArtistSlug(userId);
  }

  /// Busca el perfil del artista en la lista paginada y devuelve su slug.
  Future<String?> _fetchArtistSlug(String? userId) async {
    if (userId == null || userId.isEmpty) return null;
    String? slug;
    await recorrerPaginas(_dio, ApiConstants.artists, query: {'page_size': 100},
        alElemento: (artista) {
      if (artista['user_id']?.toString() != userId) return true;
      slug = artista['slug']?.toString();
      return false;
    });
    return slug;
  }

  // ─── API pública ──────────────────────────────────────────────────────────────

  Future<Map<String, dynamic>> getMyProfile() async {
    final userResponse = await _dio.get(ApiConstants.myProfile);
    final userData = Map<String, dynamic>.from(userResponse.data as Map);
    // #512: el contacto y las redes de la cuenta van aparte (`_cuenta`): el artista tiene los de su perfil artístico
    // con los mismos nombres de campo.
    return {...await _perfilDe(userData), '_cuenta': userData};
  }

  Future<Map<String, dynamic>> _perfilDe(Map<String, dynamic> userData) async {
    if ((userData['role'] as String?)?.toLowerCase() == 'artista') {
      // GET /artists/me/: el perfil propio en una sola petición (trae
      // artworks_count e is_following). 404 = aún no tiene perfil artístico.
      try {
        final r = await _dio.get(ApiConstants.artistMe);
        final artistData = Map<String, dynamic>.from(r.data as Map);
        artistData['avatar_url'] ??= userData['avatar_url'];
        artistData['is_verified'] ??= userData['is_verified'];
        return artistData;
      } on DioException catch (e) {
        if (e.response?.statusCode == 404) {
          final detail = e.response?.data is Map
              ? (e.response!.data as Map)['detail']?.toString() ?? ''
              : '';
          // 404 propio del endpoint: no tiene perfil. Otro 404 (backend sin
          // /artists/me/) cae a la búsqueda de antes.
          if (detail.contains('perfil de artista')) return userData;
        }
      } catch (_) {}
      try {
        // Respaldo: total de obras propias + slug (si tiene obras).
        final resumen = await _myArtworksSummary();
        // Sin obras no hay de dónde sacar el slug: se busca en la lista.
        final slug = resumen.slug ??
            await _fetchArtistSlug(userData['id']?.toString());
        if (slug != null && slug.isNotEmpty) {
          final detailRes = await _dio.get(
            ApiConstants.artistDetail.replaceAll('{slug}', slug),
          );
          final artistData = Map<String, dynamic>.from(detailRes.data as Map);
          // El serializer del backend no trae artworks_count.
          artistData['artworks_count'] ??= resumen.count;
          artistData['avatar_url'] ??= userData['avatar_url'];
          artistData['is_verified'] ??= userData['is_verified'];
          return artistData;
        }
      } catch (_) {}
    }

    return userData;
  }

  Future<Map<String, dynamic>> updateMyProfile({
    String? nombreArtistico,
    String? disciplina,
    String? biografia,
    File? foto,
    Map<String, String>? redesSociales,
    String? artistId,
    String? ciudad,
    String? tipoPerfil,
    String? correoContacto,
    String? telefonoContacto,
    List<String>? servicios,
    List<ColaboradorTaller>? colaboradores,
    Map<String, dynamic>? cambiosCuenta,
  }) async {
    // ─── 1. Obtener userId del usuario actual ─────────────────────────────────
    final userResponse = await _dio.get(ApiConstants.myProfile);
    final userData = Map<String, dynamic>.from(userResponse.data as Map);
    final userId = userData['id']?.toString();

    // ─── 2. PATCH usuario (texto + avatar en multipart si hay foto nueva) ────
    // [cambiosCuenta]: apellido, teléfono, enlaces e interruptor de la cuenta (#512)
    final cuenta = {
      if (nombreArtistico != null && nombreArtistico.isNotEmpty)
        'first_name': nombreArtistico,
      ...?cambiosCuenta,
    };
    if (foto != null) {
      final formData = FormData.fromMap({
        for (final c in cuenta.entries) c.key: c.value.toString(),
        'avatar': await MultipartFile.fromFile(
          foto.path,
          filename: foto.path.split(Platform.pathSeparator).last,
        ),
      });
      await _dio.patch(
        ApiConstants.myProfile,
        data: formData,
        options: Options(contentType: 'multipart/form-data'),
      );
    } else if (cuenta.isNotEmpty) {
      await _dio.patch(ApiConstants.myProfile, data: cuenta);
    }

    // ─── 3. Actualizar perfil artístico (solo ARTISTAs) ───────────────────────
    if ((userData['role'] as String?)?.toLowerCase() == 'artista') {
      final artistUpdates = <String, dynamic>{};
      if (nombreArtistico != null) artistUpdates['artistic_name'] = nombreArtistico;
      if (disciplina != null) artistUpdates['discipline'] = disciplina;
      if (biografia != null) artistUpdates['bio'] = biografia;
      if (ciudad != null) artistUpdates['city'] = ciudad.trim();
      if (redesSociales != null) {
        String toUrl(String? v) => v?.trim() ?? '';
        artistUpdates['instagram_url'] = toUrl(redesSociales['instagram']);
        artistUpdates['facebook_url'] = toUrl(redesSociales['facebook']);
        artistUpdates['tiktok_url'] = toUrl(redesSociales['tiktok']);
        // Se envía aunque esté vacío para poder quitar el sitio web.
        artistUpdates['website_url'] = toUrl(redesSociales['website']);
      }
      // RF41 y RF42: tipo de perfil, contacto, oficios y colaboradores. Mandar `services` o `members` reemplaza la
      // lista entera; `members` solo se manda para un taller (el backend rechaza colaboradores de un individual).
      if (tipoPerfil != null) artistUpdates['profile_type'] = tipoPerfil;
      if (correoContacto != null) artistUpdates['contact_email'] = correoContacto.trim();
      if (telefonoContacto != null) artistUpdates['contact_phone'] = telefonoContacto.trim();
      if (servicios != null) artistUpdates['services'] = servicios;
      if (colaboradores != null) {
        artistUpdates['members'] = [
          for (final c in colaboradores)
            {'name': c.nombre, 'trade': c.oficio, 'artist_slug': c.artistaSlug ?? ''},
        ];
      }

      if (artistUpdates.isNotEmpty) {
        // Resolver slug: usar el passado si es un slug real, sino buscar en lista
        String? slug = _looksLikeSlug(artistId) ? artistId : null;
        slug ??= await _mySlug(userId);

        if (slug != null && slug.isNotEmpty) {
          await _dio.patch(
            ApiConstants.artistDetail.replaceAll('{slug}', slug),
            data: artistUpdates,
            options: Options(contentType: 'application/json'),
          );
        } else {
          // El perfil de artista no existe: crear primero
          final artistName = (nombreArtistico?.isNotEmpty == true)
              ? nombreArtistico!
              : userData['first_name']?.toString() ?? 'Artista';
          final createData = <String, dynamic>{
            'artistic_name': artistName,
            ...artistUpdates,
          };
          await _dio.post(
            ApiConstants.artists,
            data: createData,
            options: Options(contentType: 'application/json'),
          );
        }
      }
    }

    // ─── 4. Refrescar y devolver datos actualizados ───────────────────────────
    return getMyProfile();
  }

  Future<Map<String, dynamic>> getProfileById(String slug) async {
    final url = ApiConstants.profileById.replaceAll('{slug}', slug);
    final response = await _dio.get(url);
    return response.data as Map<String, dynamic>;
  }

  Future<Map<String, dynamic>> followArtist(String profileId) async {
    final url = ApiConstants.artistFollow.replaceAll('{slug}', profileId);
    final response = await _dio.post(url, data: {});
    return response.data as Map<String, dynamic>;
  }

  Future<Map<String, dynamic>> unfollowArtist(String profileId) async {
    final url = ApiConstants.artistFollow.replaceAll('{slug}', profileId);
    final response = await _dio.post(url, data: {});
    return response.data as Map<String, dynamic>;
  }

  /// Artistas y músicos que sigue el usuario. Cada elemento lleva `_tipo`
  /// (`artista` | `musico`) para saber a qué pantalla navegar.
  Future<List<dynamic>> getMyFollowing() async {
    Future<List<dynamic>> fetch(String url, String tipo) async {
      try {
        final r = await _dio.get(url);
        return resultadosDe(r.data)
            .whereType<Map>()
            .map((e) => {...e.cast<String, dynamic>(), '_tipo': tipo})
            .toList();
      } on DioException catch (e) {
        if (e.response?.statusCode == 404) return [];
        rethrow;
      }
    }

    final results = await Future.wait([
      fetch(ApiConstants.artistsFollowing, 'artista'),
      fetch(ApiConstants.musiciansFollowing, 'musico'),
    ]);
    return [...results[0], ...results[1]];
  }
}
