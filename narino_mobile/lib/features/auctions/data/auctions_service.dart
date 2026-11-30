import 'package:dio/dio.dart';

import '../../../core/constants/api_constants.dart';
import '../../../core/network/api_client.dart';

class AuctionsService {
  Dio get _dio => ApiClient.instance.dio;

  /// Lista de subastas, filtrada por `status` y, con sesión, por
  /// `?mine=true` (las que vendo) o `?participating=true` (en las que pujé).
  /// El backend ya trae `artwork_title`, `artwork_image_url` y `artist_name`;
  /// solo si faltan (backend viejo) se buscan las obras aparte.
  Future<List<dynamic>> getAuctions({
    String? estado,
    bool mine = false,
    bool participating = false,
  }) async {
    final qp = <String, dynamic>{'page_size': 100};
    if (estado != null && estado.isNotEmpty) qp['status'] = estado.toUpperCase();
    if (mine) qp['mine'] = 'true';
    if (participating) qp['participating'] = 'true';

    final r = await _dio.get(ApiConstants.auctions, queryParameters: qp);
    final data = r.data;
    final raw = data is List
        ? data
        : (data is Map ? (data['results'] as List? ?? const []) : const []);
    final subastas =
        raw.whereType<Map>().map((e) => e.cast<String, dynamic>()).toList();

    final ids = subastas
        .where((s) => s['artwork_title'] == null)
        .map(_obraId)
        .where((id) => id.isNotEmpty)
        .toSet();
    final obras = await _artworksById(ids);
    return subastas.map((s) => _conObra(s, obras[_obraId(s)])).toList();
  }

  static String _obraId(Map<String, dynamic> s) =>
      (s['artwork_id'] ?? s['artwork'] ?? '').toString();

  /// Copia los datos de la obra a las claves que lee `AuctionModel.fromJson`.
  static Map<String, dynamic> _conObra(
      Map<String, dynamic> subasta, Map<String, dynamic>? obra) {
    if (obra == null) return subasta;
    final slug = obra['artist_slug']?.toString() ?? '';
    return {
      ...subasta,
      'obra_titulo': obra['title'],
      'imagen_url': obra['main_image_url'],
      'artista_nombre': obra['artista_nombre'] ??
          slug
              .split('-')
              .where((w) => w.isNotEmpty)
              .map((w) => '${w[0].toUpperCase()}${w.substring(1)}')
              .join(' '),
    };
  }

  /// Busca las obras por id en la LISTA (el detalle suma vistas). Primero las
  /// que están en subasta y, si falta alguna, recorre el catálogo general.
  Future<Map<String, Map<String, dynamic>>> _artworksById(Set<String> ids) async {
    final found = <String, Map<String, dynamic>>{};
    if (ids.isEmpty) return found;

    Future<void> recorrer(Map<String, dynamic> query, int maxPaginas) async {
      String? nextUrl = ApiConstants.artworks;
      Map<String, dynamic>? qp = query;
      var paginas = 0;
      while (nextUrl != null &&
          found.length < ids.length &&
          paginas < maxPaginas) {
        final r = await _dio.get(nextUrl, queryParameters: qp);
        qp = null; // `next` ya trae los parámetros
        paginas++;
        final data = r.data;
        final results =
            data is Map ? data['results'] as List? ?? const [] : const [];
        for (final item in results.whereType<Map>()) {
          final id = item['id']?.toString();
          if (id != null && ids.contains(id)) {
            found[id] = item.cast<String, dynamic>();
          }
        }
        final next = data is Map ? data['next']?.toString() : null;
        nextUrl = (next != null && next.isNotEmpty) ? next : null;
      }
    }

    try {
      await recorrer({'status': 'EN_SUBASTA', 'page_size': 100}, 3);
      if (found.length < ids.length) await recorrer({'page_size': 100}, 3);
    } catch (_) {
      // Sin enriquecimiento: la tarjeta muestra los datos básicos.
    }
    return found;
  }

  Future<Map<String, dynamic>> getAuctionDetail(String id) async {
    final r = await _dio.get('${ApiConstants.auctions}$id/');
    var subasta = (r.data as Map).cast<String, dynamic>();
    // Historial público de pujas (GET /auctions/{id}/bids/), más reciente
    // primero, con `bidder_name` e `is_mine`.
    try {
      final b = await _dio.get('${ApiConstants.auctions}$id/bids/',
          queryParameters: {'page_size': 20});
      final data = b.data;
      final pujas = data is List
          ? data
          : (data is Map ? data['results'] as List? ?? const [] : const []);
      subasta = {...subasta, 'bids': pujas};
    } catch (_) {
      // Sin historial: el detalle sigue con las pujas en vivo.
    }
    if (subasta['artwork_title'] != null) return subasta;
    final obraId = _obraId(subasta);
    if (obraId.isEmpty) return subasta;
    // En el detalle sí se abre la obra: es una visita real del usuario.
    try {
      final o = await _dio
          .get(ApiConstants.artworkDetail.replaceAll('{id}', obraId));
      return _conObra(subasta, (o.data as Map).cast<String, dynamic>());
    } catch (_) {
      return subasta;
    }
  }

  Future<Map<String, dynamic>> createAuction({
    required String obraId,
    required double precioBase,
    required int duracionDias,
    required DateTime fechaInicio,
  }) async {
    final startsAt = fechaInicio;
    final endsAt = fechaInicio.add(Duration(days: duracionDias));
    final r = await _dio.post(
      ApiConstants.auctions,
      data: {
        'artwork': obraId,
        'base_price': precioBase,
        'starts_at': startsAt.toUtc().toIso8601String(),
        'ends_at': endsAt.toUtc().toIso8601String(),
      },
    );
    return (r.data as Map).cast<String, dynamic>();
  }

  /// Edita una subasta PENDIENTE (`PATCH auctions/{id}/`). La obra no se cambia.
  /// Solo viaja lo que cambió: sin [fechaInicio] ni [fechaFin] el cuerpo es solo
  /// `base_price`. Las fechas van en UTC (con zona), no como hora local sin zona.
  Future<Map<String, dynamic>> updateAuction({
    required String id,
    required double precioBase,
    DateTime? fechaInicio,
    DateTime? fechaFin,
  }) async {
    final r = await _dio.patch(
      '${ApiConstants.auctions}$id/',
      data: {
        'base_price': precioBase,
        if (fechaInicio != null)
          'starts_at': fechaInicio.toUtc().toIso8601String(),
        if (fechaFin != null) 'ends_at': fechaFin.toUtc().toIso8601String(),
      },
    );
    return (r.data as Map).cast<String, dynamic>();
  }

  /// Cancela una subasta PENDIENTE (`DELETE auctions/{id}/`).
  Future<void> deleteAuction(String id) async {
    await _dio.delete('${ApiConstants.auctions}$id/');
  }

  Future<Map<String, dynamic>> bid({
    required String auctionId,
    required double monto,
  }) async {
    final url = ApiConstants.auctionBid.replaceFirst('{id}', auctionId);
    final r = await _dio.post(url, data: {'amount': monto});
    return (r.data as Map).cast<String, dynamic>();
  }
}
