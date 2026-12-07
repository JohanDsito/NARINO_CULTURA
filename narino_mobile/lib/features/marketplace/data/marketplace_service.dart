import 'package:dio/dio.dart';

import '../../../core/constants/api_constants.dart';
import '../../../core/network/api_client.dart';
import '../../../core/network/paginado.dart';
import '../../artworks/data/obras_por_id.dart';

class MarketplaceService {
  Dio get _dio => ApiClient.instance.dio;

  // ── helpers ──────────────────────────────────────────────────────────────

  /// Obras del catálogo indexadas por id, buscando solo las de [ids] (hasta 5 páginas).
  Future<Map<String, Map<String, dynamic>>> _artworksById(Set<String> ids) =>
      obrasPorId(_dio, ids, const [(query: {'page_size': 100}, maxPaginas: 5)]);

  String _nameFromSlug(String? slug) {
    if (slug == null || slug.isEmpty) return '';
    return slug
        .split('-')
        .map((w) => w.isEmpty ? w : '${w[0].toUpperCase()}${w.substring(1)}')
        .join(' ');
  }

  // ── carrito ───────────────────────────────────────────────────────────────

  Future<List<Map<String, dynamic>>> _rawCart() async {
    final r = await _dio.get(ApiConstants.cart);
    final data = r.data;
    final List<dynamic> raw;
    if (data is List) {
      raw = data;
    } else if (data is Map) {
      raw = (data['items'] as List?) ?? (data['results'] as List?) ?? [];
    } else {
      return [];
    }
    return raw.whereType<Map>().map((e) => e.cast<String, dynamic>()).toList();
  }

  /// Carrito. El backend ya trae título, precio y estado de cada obra; solo
  /// falta imagen y artista, que se completan con una sola consulta de lista.
  Future<List<dynamic>> getCart() async {
    final items = await _rawCart();
    final obras = await _artworksById(
      items.map((i) => i['artwork']?.toString() ?? '').where((id) => id.isNotEmpty).toSet(),
    );
    return items.map((item) {
      final base = Map<String, dynamic>.from(item);
      final obra = obras[base['artwork']?.toString()];
      if (obra != null) {
        base['artista_nombre'] = obra['artist_name']?.toString() ??
            obra['artista_nombre']?.toString() ??
            _nameFromSlug(obra['artist_slug']?.toString());
        base['imagen_url'] = obra['main_image_url']?.toString() ?? '';
      }
      return base;
    }).toList();
  }

  Future<void> addToCart(String obraId) async {
    await _dio.post(ApiConstants.cartItems, data: {'artwork_id': obraId});
  }

  Future<void> removeFromCart(String obraId) async {
    await _dio.delete(
      ApiConstants.cartItems,
      data: {'artwork_id': obraId},
    );
  }

  Future<void> clearCart() async {
    final items = await _rawCart();
    for (final item in items) {
      final obraId = item['artwork']?.toString() ?? item['obra_id']?.toString();
      if (obraId != null && obraId.isNotEmpty) {
        try {
          await removeFromCart(obraId);
        } catch (_) {}
      }
    }
  }

  /// Favoritos. El backend ya manda título, precio, estado, imagen y artista de
  /// cada obra: no hace falta volver a consultar el catálogo.
  Future<List<dynamic>> getFavorites() async {
    final r = await _dio.get(ApiConstants.favorites);
    return resultadosDe(r.data);
  }

  Future<void> addFavorite(String obraId) async {
    try {
      await _dio.post(ApiConstants.favorites, data: {'artwork_id': obraId});
    } on DioException catch (e) {
      // 400 = restricción única: ya es favorito → idempotente, no lanzar
      if (e.response?.statusCode != 400) rethrow;
    }
  }

  Future<void> removeFavorite(String obraId) async {
    try {
      await _dio.delete(ApiConstants.favorites, data: {'artwork_id': obraId});
    } on DioException catch (e) {
      // 400 = no era favorito → idempotente, no lanzar
      if (e.response?.statusCode != 400) rethrow;
    }
  }

  /// [entrega]: `address_id`, `deliveries` y `expected_total` (V-0037).
  Future<Map<String, dynamic>> createOrder(Map<String, dynamic> entrega) async {
    final r = await _dio.post(ApiConstants.checkout, data: entrega);
    return (r.data as Map).cast<String, dynamic>();
  }

  /// Los pedidos de quien compra. Pide hasta 100 (el máximo del backend), como la web: antes llegaban solo los 20
  /// más recientes. [filtros]: los de HU-24 (`status`, `date_from`, `date_to`).
  Future<List<dynamic>> getOrders({Map<String, String> filtros = const {}}) async {
    final r = await _dio.get(ApiConstants.orders, queryParameters: {'page_size': 100, ...filtros});
    return resultadosDe(r.data);
  }

  Future<Map<String, dynamic>> getOrderDetail(String id) async {
    try {
      final url = ApiConstants.orderDetail.replaceAll('{id}', id);
      final r = await _dio.get(url);
      return (r.data as Map).cast<String, dynamic>();
    } on DioException catch (e) {
      // Si el endpoint individual no existe en el backend, filtramos la lista
      if (e.response?.statusCode == 404) {
        final orders = await getOrders();
        final order = orders.firstWhere(
          (o) => o['id']?.toString() == id || o['order_id']?.toString() == id,
          orElse: () => <String, dynamic>{},
        );
        if ((order as Map).isNotEmpty) return Map<String, dynamic>.from(order);
        return {'id': id, 'items': [], 'status': 'unknown', 'total_amount': 0};
      }
      rethrow;
    }
  }

  Future<void> declineOffer(String orderId) async {
    await _dio.post(ApiConstants.orderDeclineOffer.replaceAll('{id}', orderId));
  }

  Future<Map<String, dynamic>> initiatePayment(String orderId) async {
    final r = await _dio.post(
      ApiConstants.initiatePayment,
      data: {'order_id': orderId},
    );
    return (r.data as Map).cast<String, dynamic>();
  }

  Future<Map<String, dynamic>> getPaymentStatus(String orderId) async {
    final orders = await getOrders();
    final order = orders.firstWhere(
      (o) => o['id']?.toString() == orderId,
      orElse: () => <String, dynamic>{},
    );
    final rawStatus =
        (order as Map)['status']?.toString().toUpperCase() ?? 'PENDIENTE';
    final normalizedStatus = switch (rawStatus) {
      'PAGADO' => 'completado',
      'CANCELADO' => 'fallido',
      'REEMBOLSADO' => 'reembolsado',
      _ => 'pendiente',
    };
    return {'status': normalizedStatus};
  }

  Future<List<dynamic>> getPurchaseHistory({Map<String, String> filtros = const {}}) async {
    return getOrders(filtros: filtros);
  }

  Future<List<dynamic>> getSalesHistory() async {
    final r = await _dio.get(ApiConstants.salesHistory);
    return resultadosDe(r.data);
  }
}
