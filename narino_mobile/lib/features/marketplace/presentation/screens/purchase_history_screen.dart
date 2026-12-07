import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/theme/nc_theme.dart';
import '../../../../core/utils/glosario.dart';
import '../../../../shared/widgets/design/design.dart';
import '../../domain/filtro_compras.dart';
import '../../domain/order_model.dart';
import '../providers/cart_provider.dart';
import '../widgets/tienda_ui.dart';
import 'purchase_history_screen/fechas_de_compra.dart';

/// Las compras con los filtros de HU-24, que aplica el backend.
final _purchaseHistoryProvider =
    FutureProvider.autoDispose.family<List<OrderModel>, FiltroCompras>((ref, filtro) async {
  final list = await ref.read(marketplaceRepositoryProvider).getPurchaseHistory(filtro: filtro);
  return [...list]..sort((a, b) => b.creadoEn.compareTo(a.creadoEn));
});

final _filtros = <(String, String)>[
  ('todos', 'Todas'),
  ('completado', Glosario.pedidoPlural('completado')),
  ('pendiente', Glosario.pedidoPlural('pendiente')),
  ('fallido', Glosario.pedidoPlural('fallido')),
  ('reembolsado', Glosario.pedidoPlural('reembolsado')),
];

class PurchaseHistoryScreen extends ConsumerStatefulWidget {
  const PurchaseHistoryScreen({super.key, this.hoy});

  /// El día de hoy para el selector de fechas (por defecto, el del reloj).
  final DateTime? hoy;

  @override
  ConsumerState<PurchaseHistoryScreen> createState() =>
      _PurchaseHistoryScreenState();
}

class _PurchaseHistoryScreenState extends ConsumerState<PurchaseHistoryScreen> {
  FiltroCompras _filtro = const FiltroCompras();

  List<Widget> get _encabezado => [
        EstadoFiltroChips(
          opciones: _filtros,
          selected: _filtro.estado,
          onSelect: (v) => setState(() => _filtro = _filtro.conEstado(v)),
        ),
        FechasDeCompra(
          filtro: _filtro,
          hoy: widget.hoy,
          onCambio: (desde, hasta) => setState(() => _filtro = _filtro.conFechas(desde, hasta)),
        ),
        const SizedBox(height: 8),
      ];

  @override
  Widget build(BuildContext context) {
    final nc = context.nc;
    final async = ref.watch(_purchaseHistoryProvider(_filtro));

    return Scaffold(
      appBar: AppBar(title: const Text('Mis compras')),
      body: async.when(
        // Con un filtro puesto, los filtros siguen a la vista mientras llega la lista
        loading: () => _filtro.activo
            ? ListView(children: [
                ..._encabezado,
                const Padding(
                  padding: EdgeInsets.only(top: 32),
                  child: Center(child: CircularProgressIndicator()),
                ),
              ])
            : const Center(child: CircularProgressIndicator()),
        error: (e, _) => ListView(children: [
          NcEmptyState(
            icon: Icons.cloud_off_rounded,
            accent: nc.tomateA,
            title: 'No pudimos cargar tus compras',
            message: e.toString(),
            actionLabel: 'Reintentar',
            onAction: () => ref.invalidate(_purchaseHistoryProvider(_filtro)),
          ),
        ]),
        data: (orders) {
          if (orders.isEmpty && !_filtro.activo) {
            return ListView(children: [
              NcEmptyState(
                icon: Icons.receipt_long_outlined,
                accent: nc.tienda,
                title: 'Aún no has comprado obras',
                message: 'Cuando compres, aquí verás el estado del pago y tu '
                    'comprobante.',
                actionLabel: 'Ir a la tienda',
                onAction: () => context.go('/marketplace'),
                padding: const EdgeInsets.fromLTRB(16, 40, 16, 0),
              ),
            ]);
          }
          return RefreshIndicator(
            onRefresh: () async => ref.invalidate(_purchaseHistoryProvider(_filtro)),
            child: ListView(
              padding: const EdgeInsets.only(bottom: 24),
              children: [
                ..._encabezado,
                if (orders.isEmpty)
                  NcEmptyState(
                    icon: Icons.filter_alt_off_outlined,
                    accent: nc.azulA,
                    title: 'Nada por aquí',
                    message: 'No tienes compras con estos filtros.',
                  )
                else
                  for (final o in orders)
                    Padding(
                      padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
                      child: OrderCard(order: o),
                    ),
              ],
            ),
          );
        },
      ),
    );
  }
}
