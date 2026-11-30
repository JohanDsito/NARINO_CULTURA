import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/marketplace_repository.dart';
import '../../domain/marketplace_state.dart';
import '../../../../core/providers/sin_estado_tras_desechar.dart';

final marketplaceRepositoryProvider =
    Provider<MarketplaceRepository>((ref) => MarketplaceRepository());

final cartProvider = StateNotifierProvider<CartNotifier, CartState>(
  (ref) => CartNotifier(ref.read(marketplaceRepositoryProvider)),
);

class CartNotifier extends StateNotifier<CartState>
    with SinEstadoTrasDesechar<CartState> {
  CartNotifier(this._repo) : super(const CartState());

  final MarketplaceRepository _repo;

  Future<void> loadCart() async {
    state = state.copyWith(status: MarketplaceStatus.loading, clearError: true);
    try {
      // Se espera ANTES de leer `state`: durante la carga pueden haber
      // cambiado otros campos (p. ej. `pending`) y no deben pisarse.
      final items = await _repo.getCart();
      state = state.copyWith(status: MarketplaceStatus.success, items: items);
    } catch (e) {
      state = state.copyWith(
        status: MarketplaceStatus.error,
        errorMessage: e.toString(),
      );
    }
  }

  Future<bool> addToCart(String obraId) async {
    try {
      await _repo.addToCart(obraId);
      await loadCart();
      return true;
    } catch (e) {
      state = state.copyWith(errorMessage: e.toString());
      return false;
    }
  }

  Future<bool> removeFromCart(String obraId) async {
    try {
      await _repo.removeFromCart(obraId);
      state = state.copyWith(
        items: state.items.where((i) => i.obraId != obraId).toList(),
      );
      return true;
    } catch (e) {
      state = state.copyWith(errorMessage: e.toString());
      return false;
    }
  }

  Future<bool> clearCart() async {
    try {
      await _repo.clearCart();
      state = state.copyWith(items: []);
      return true;
    } catch (e) {
      state = state.copyWith(errorMessage: e.toString());
      return false;
    }
  }
}
