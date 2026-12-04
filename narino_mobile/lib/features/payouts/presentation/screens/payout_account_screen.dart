import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/theme/app_typography.dart';
import '../../../../core/theme/nc_theme.dart';
import '../../../../shared/widgets/design/design.dart';
import '../../domain/datos_de_pago_model.dart';
import '../providers/payouts_provider.dart';
import 'payout_account_screen/datos_de_pago_form.dart';

/// «Datos de pago» (#480): a quién y adónde le transfiere la plataforma al artista lo que le corresponde de sus
/// ventas. Solo él los ve completos (y el equipo que hace los pagos).
class PayoutAccountScreen extends ConsumerWidget {
  const PayoutAccountScreen({super.key});

  static Future<void> _guardar(BuildContext context, DatosDePagoModel datos) async {
    final messenger = ScaffoldMessenger.of(context);
    // Se toma antes de esperar: si la persona sale mientras se guarda, `ref` ya no sirve
    final contenedor = ProviderScope.containerOf(context, listen: false);
    await contenedor.read(payoutsRepositoryProvider).guardarDatosDePago(datos);
    contenedor
      ..invalidate(datosDePagoProvider)
      ..invalidate(misPagosProvider);
    messenger.showSnackBar(const SnackBar(content: Text('Guardamos tus datos de pago.')));
    if (context.mounted) context.pop();
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final nc = context.nc;
    final async = ref.watch(datosDePagoProvider);
    return Scaffold(
      appBar: AppBar(title: const Text('Datos de pago')),
      body: async.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => ListView(children: [
          NcEmptyState(
            icon: Icons.cloud_off_rounded,
            accent: nc.tomateA,
            title: 'No pudimos cargar tus datos de pago',
            message: e.toString(),
            actionLabel: 'Reintentar',
            onAction: () => ref.invalidate(datosDePagoProvider),
          ),
        ]),
        data: (datos) => ListView(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
          children: [
            Text(
              'Aquí te transferimos lo que te corresponde de tus ventas. Solo tú y el equipo que hace los pagos ven estos datos.',
              style: AppTypography.bodyMedium(color: nc.textSecondary),
            ),
            const SizedBox(height: 16),
            DatosDePagoForm(inicial: datos, guardar: (d) => _guardar(context, d)),
          ],
        ),
      ),
    );
  }
}
