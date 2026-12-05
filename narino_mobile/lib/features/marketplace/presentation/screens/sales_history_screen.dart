import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../core/theme/nc_theme.dart';
import '../../../../shared/widgets/design/design.dart';
import '../../../shipping/presentation/widgets/envio_del_vendedor.dart';
import '../../domain/order_model.dart';
import '../providers/cart_provider.dart';
import '../widgets/tienda_ui.dart';
import 'sales_history_screen/ventas_stat.dart';

final _salesHistoryProvider =
    FutureProvider.autoDispose<List<OrderModel>>((ref) async {
  final list = await ref.read(marketplaceRepositoryProvider).getSalesHistory();
  return [...list]..sort((a, b) => b.creadoEn.compareTo(a.creadoEn));
});

/// Ventas del artista (el backend solo devuelve órdenes pagadas).
class SalesHistoryScreen extends ConsumerWidget {
  const SalesHistoryScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final nc = context.nc;
    final async = ref.watch(_salesHistoryProvider);

    return Scaffold(
      appBar: AppBar(title: const Text('Mis ventas')),
      body: async.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => ListView(children: [
          NcEmptyState(
            icon: Icons.cloud_off_rounded,
            accent: nc.tomateA,
            title: 'No pudimos cargar tus ventas',
            message: e.toString(),
            actionLabel: 'Reintentar',
            onAction: () => ref.invalidate(_salesHistoryProvider),
          ),
        ]),
        data: (orders) {
          final now = DateTime.now();
          final pagadas = orders.where((o) => o.isCompletado).toList();
          final mes = pagadas
              .where((o) =>
                  o.creadoEn.year == now.year && o.creadoEn.month == now.month)
              .fold<double>(0, (s, o) => s + o.montoVenta);
          final total = pagadas.fold<double>(0, (s, o) => s + o.montoVenta);
          final obras = pagadas.fold<int>(0, (s, o) => s + o.items.length);
          // V-0037: lo que falta entregar, lo más antiguo primero (su plazo vence antes)
          final porEntregar = orders.where((o) => o.porEntregar).toList()
            ..sort((a, b) => a.creadoEn.compareTo(b.creadoEn));

          return RefreshIndicator(
            onRefresh: () async => ref.invalidate(_salesHistoryProvider),
            child: ListView(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
              children: [
                NcCard(
                  padding: const EdgeInsets.all(18),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('GANADO ESTE MES',
                          style: AppTypography.kicker(color: nc.oroA.ink)),
                      const SizedBox(height: 6),
                      Text(formatCOP(mes),
                          style:
                              AppTypography.displayBlack(color: nc.tienda.ink)
                                  .copyWith(fontSize: 34)),
                      const SizedBox(height: 16),
                      const NcSerpentina(width: double.infinity, height: 3),
                      const SizedBox(height: 16),
                      Row(
                        children: [
                          Expanded(
                            child: VentasStat(
                              label: 'Total histórico',
                              value: formatCOP(total),
                              accent: nc.oroA,
                            ),
                          ),
                          Expanded(
                            child: VentasStat(
                              label: 'Obras vendidas',
                              value: '$obras',
                              accent: nc.successA,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 22),
                if (porEntregar.isNotEmpty) ...[
                  Semantics(
                    header: true,
                    child: Text('Pedidos por entregar (${porEntregar.length})',
                        style: AppTypography.displaySemiBold(color: nc.textPrimary)),
                  ),
                  const SizedBox(height: 12),
                  for (final v in porEntregar)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 12),
                      child: EnvioDelVendedor(
                        key: ValueKey(v.id),
                        venta: v,
                        onCambio: () => ref.invalidate(_salesHistoryProvider),
                      ),
                    ),
                  const SizedBox(height: 10),
                ],
                if (orders.isEmpty)
                  NcEmptyState(
                    icon: Icons.trending_up_rounded,
                    accent: nc.oroA,
                    title: 'Tu primera venta está cerca',
                    message: 'Publica obras con buenas fotos y precio claro '
                        'para que el público las encuentre.',
                    actionLabel: 'Publicar una obra',
                    onAction: () => context.push('/artworks/publish'),
                    padding: EdgeInsets.zero,
                  )
                else ...[
                  Text('Historial',
                      style:
                          AppTypography.displaySemiBold(color: nc.textPrimary)),
                  const SizedBox(height: 12),
                  for (final o in orders)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 12),
                      child: OrderCard(order: o, esVenta: true),
                    ),
                ],
              ],
            ),
          );
        },
      ),
    );
  }
}
