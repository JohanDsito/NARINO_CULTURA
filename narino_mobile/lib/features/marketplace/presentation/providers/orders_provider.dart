import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/marketplace_repository.dart';
import '../../domain/marketplace_state.dart';
import '../../domain/order_model.dart';
import 'cart_provider.dart';
import '../../../../core/providers/sin_estado_tras_desechar.dart';
import '../../../shipping/data/shipping_repository.dart' show TotalCambiado;

final ordersProvider = StateNotifierProvider<OrdersNotifier, OrdersState>(
  (ref) => OrdersNotifier(ref.read(marketplaceRepositoryProvider)),
);

final orderDetailProvider = FutureProvider.family<OrderModel, String>(
  (ref, id) async => ref.read(marketplaceRepositoryProvider).getOrderDetail(id),
);

class OrdersNotifier extends StateNotifier<OrdersState>
    with SinEstadoTrasDesechar<OrdersState> {
  OrdersNotifier(this._repo) : super(const OrdersState());

  final MarketplaceRepository _repo;
  Timer? _pollingTimer;

  @override
  void dispose() {
    _pollingTimer?.cancel();
    super.dispose();
  }

  Future<void> loadOrders() async {
    state = state.copyWith(status: MarketplaceStatus.loading, clearError: true);
    try {
      // Se espera ANTES de leer `state`: durante la carga pueden haber
      // cambiado otros campos (p. ej. `pending`) y no deben pisarse.
      final orders = await _repo.getOrders();
      state = state.copyWith(status: MarketplaceStatus.success, orders: orders);
    } catch (e) {
      state = state.copyWith(
        status: MarketplaceStatus.error,
        errorMessage: e.toString(),
      );
    }
  }

  /// Crea la orden con la entrega elegida (V-0037). Si el total cambió, lanza [TotalCambiado] para que la pantalla
  /// lo diga y vuelva a cotizar.
  Future<OrderModel?> createOrder(Map<String, dynamic> entrega) async {
    try {
      final order = await _repo.createOrder(entrega);
      state = state.copyWith(orders: [order, ...state.orders]);
      return order;
    } on TotalCambiado {
      rethrow;
    } catch (e) {
      state = state.copyWith(errorMessage: e.toString());
      return null;
    }
  }

  Future<String?> initiatePayment(String orderId) async {
    try {
      return await _repo.initiatePayment(orderId);
    } catch (e) {
      state = state.copyWith(errorMessage: e.toString());
      return null;
    }
  }

  void startPaymentPolling({
    required String orderId,
    required void Function(String estado) onEstado,
    Duration interval = const Duration(seconds: 5),
  }) {
    _pollingTimer?.cancel();
    _pollingTimer = Timer.periodic(interval, (_) async {
      try {
        final estado = await _repo.getPaymentStatus(orderId);
        onEstado(estado);
      } catch (_) {}
    });
  }

  void stopPaymentPolling() {
    _pollingTimer?.cancel();
    _pollingTimer = null;
  }
}
