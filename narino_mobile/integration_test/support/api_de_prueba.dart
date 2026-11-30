import 'package:narino_cultura/core/constants/api_constants.dart';
import 'package:narino_cultura/core/network/api_client.dart';
import 'package:narino_cultura/core/utils/storage_utils.dart';
import 'package:narino_cultura/features/marketplace/data/marketplace_repository.dart';

/// Preparación y comprobaciones contra el backend local, con el mismo
/// `ApiClient` (y su interceptor JWT) que usa la app. Requiere que
/// `prepararArranque()` ya haya corrido.
class ApiDePrueba {
  ApiDePrueba._();

  static final MarketplaceRepository _marketplace = MarketplaceRepository();

  /// Inicia sesión por la API y guarda los tokens donde los busca la app.
  static Future<void> iniciarSesion(String email, String password) async {
    if (email.isEmpty || password.isEmpty) {
      throw StateError(
          'Pasa --dart-define=TEST_EMAIL=... y --dart-define=TEST_PASSWORD=...');
    }
    final r = await ApiClient.instance.dio.post(
      ApiConstants.login,
      data: {'email': email, 'password': password},
    );
    final data = r.data as Map<String, dynamic>;
    await StorageUtils.saveTokens(
      accessToken: data['access'] as String,
      refreshToken: data['refresh'] as String,
    );
  }

  /// Id de la obra con ese título exacto (falla si no existe en el backend).
  static Future<String> idDeObra(String titulo) async {
    final r = await ApiClient.instance.dio
        .get(ApiConstants.artworks, queryParameters: {'search': titulo});
    final data = r.data;
    final lista = (data is Map ? data['results'] : data) as List<dynamic>;
    final obra = lista.cast<Map<String, dynamic>>().firstWhere(
          (o) => o['title'] == titulo,
          orElse: () => throw StateError(
              'No está la obra «$titulo»: ¿corriste seed_demo en el backend?'),
        );
    return obra['id'].toString();
  }

  /// Deja el carrito y los favoritos vacíos, para que cada prueba empiece igual.
  static Future<void> limpiarCarritoYFavoritos() async {
    await _marketplace.clearCart();
    for (final f in await _marketplace.getFavorites()) {
      await _marketplace.removeFavorite(f.obraId);
    }
  }

  static Future<void> agregarAlCarrito(String obraId) =>
      _marketplace.addToCart(obraId);

  static Future<bool> estaEnElCarrito(String obraId) async =>
      (await _marketplace.getCart()).any((i) => i.obraId == obraId);

  static Future<bool> esFavorita(String obraId) async =>
      (await _marketplace.getFavorites()).any((f) => f.obraId == obraId);
}
