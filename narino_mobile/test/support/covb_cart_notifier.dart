// Carrito con estado fijo y resultado de `addToCart` configurable.
import 'package:narino_cultura/features/marketplace/data/marketplace_repository.dart';
import 'package:narino_cultura/features/marketplace/domain/marketplace_state.dart';
import 'package:narino_cultura/features/marketplace/presentation/providers/cart_provider.dart';

class CovbCartNotifier extends CartNotifier {
  CovbCartNotifier(
      {CartState inicial = const CartState(), this.agregarOk = true})
      : super(MarketplaceRepository()) {
    state = inicial;
  }

  bool agregarOk;
  String? errorAlAgregar;
  final agregadas = <String>[];

  /// Si no es null, `addToCart` espera a que se complete.
  Future<void>? puerta;

  @override
  Future<bool> addToCart(String obraId) async {
    agregadas.add(obraId);
    if (puerta != null) await puerta;
    if (!agregarOk && errorAlAgregar != null) {
      state = state.copyWith(errorMessage: errorAlAgregar);
    }
    return agregarOk;
  }
}
