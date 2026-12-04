import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/theme/app_typography.dart';
import '../../../../core/theme/nc_theme.dart';
import '../../../../core/utils/money.dart';
import '../../../../shared/widgets/design/design.dart';
import '../../../marketplace/presentation/screens/sales_history_screen/ventas_stat.dart';
import '../providers/payouts_provider.dart';
import 'my_payouts_screen/liquidacion_card.dart';

/// «Mis pagos» (#480): lo que la plataforma le debe al artista por sus ventas y lo que ya le transfirió.
class MyPayoutsScreen extends ConsumerWidget {
  const MyPayoutsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final nc = context.nc;
    final async = ref.watch(misPagosProvider);
    return Scaffold(
      appBar: AppBar(title: const Text('Mis pagos')),
      body: async.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => ListView(children: [
          NcEmptyState(
            icon: Icons.cloud_off_rounded,
            accent: nc.tomateA,
            title: 'No pudimos cargar tus pagos',
            message: e.toString(),
            actionLabel: 'Reintentar',
            onAction: () => ref.invalidate(misPagosProvider),
          ),
        ]),
        data: (pagos) => RefreshIndicator(
          onRefresh: () async => ref.invalidate(misPagosProvider),
          child: ListView(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
            children: [
              NcCard(
                padding: const EdgeInsets.all(18),
                child: Row(
                  children: [
                    Expanded(
                      child: VentasStat(
                          label: 'Retenido hasta la entrega', value: formatCOP(pagos.retenido), accent: nc.azulA),
                    ),
                    Expanded(child: VentasStat(label: 'Por pagarte', value: formatCOP(pagos.porPagar), accent: nc.oroA)),
                    Expanded(child: VentasStat(label: 'Ya te pagamos', value: formatCOP(pagos.pagado), accent: nc.successA)),
                  ],
                ),
              ),
              const SizedBox(height: 14),
              NcCard(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      pagos.destino == null
                          ? 'Todavía no registras tus datos de pago: sin ellos no podemos transferirte.'
                          : 'Te transferimos a ${pagos.destino}.',
                      style: AppTypography.bodyMedium(color: nc.textSecondary),
                    ),
                    const SizedBox(height: 10),
                    NcSecondaryButton(
                      label: pagos.destino == null ? 'Registrar datos de pago' : 'Cambiar datos de pago',
                      onPressed: () => context.push('/profile/payout-account'),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 22),
              if (pagos.liquidaciones.isEmpty)
                NcEmptyState(
                  icon: Icons.account_balance_wallet_outlined,
                  accent: nc.oroA,
                  title: 'Aún no tienes pagos',
                  message: 'Cuando vendas una obra, aquí verás lo que te corresponde.',
                  padding: EdgeInsets.zero,
                )
              else
                for (final p in pagos.liquidaciones)
                  Padding(padding: const EdgeInsets.only(bottom: 12), child: LiquidacionCard(payout: p)),
            ],
          ),
        ),
      ),
    );
  }
}
