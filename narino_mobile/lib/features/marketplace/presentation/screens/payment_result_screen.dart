import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/theme/app_typography.dart';
import '../../../../core/theme/nc_theme.dart';
import '../../../../shared/widgets/design/design.dart';
import '../widgets/tienda_ui.dart';

/// Resultado del pago en Wompi: celebración si salió bien, salida clara si no.
class PaymentResultScreen extends StatelessWidget {
  const PaymentResultScreen({
    super.key,
    required this.orderId,
    required this.success,
    this.pagarAntesDe,
    this.ahora = DateTime.now,
  });

  final String orderId;
  final bool success;

  /// Plazo de una orden de subasta. Si el pago se rechaza antes de él, la obra sigue reservada y en «Mis compras»
  /// hay una orden nueva para intentarlo otra vez (revisión de #511); si ya pasó, la subasta siguió su curso.
  final DateTime? pagarAntesDe;
  final DateTime Function() ahora;

  String get _mensajeFallido {
    final plazo = pagarAntesDe;
    if (plazo == null) {
      return 'No pudimos confirmar el pago de la orden ${codigoOrden(orderId)}. '
          'No se hizo ningún cobro. Las obras que siguen disponibles volvieron '
          'a tu carrito: puedes intentarlo de nuevo.';
    }
    if (plazo.isAfter(ahora())) {
      return 'Tu pago fue rechazado y no se hizo ningún cobro. La obra sigue '
          'reservada para ti: puedes intentarlo de nuevo antes del '
          '${fechaYHora(plazo.toLocal())} desde «Mis compras».';
    }
    return 'Tu pago fue rechazado y el plazo para pagar esta subasta ya venció. '
        'No se hizo ningún cobro.';
  }

  @override
  Widget build(BuildContext context) {
    final nc = context.nc;
    final accent = success ? nc.successA : nc.tomateA;

    return Scaffold(
      backgroundColor: nc.bg,
      body: Stack(
        children: [
          const Positioned.fill(child: CarnavalBackground()),
          SafeArea(
            child: Center(
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(20),
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 460),
                  child: NcCard(
                    padding: const EdgeInsets.fromLTRB(22, 28, 22, 22),
                    child: Column(
                      children: [
                        NcAccentIcon(
                          icon: success
                              ? Icons.celebration_outlined
                              : Icons.error_outline_rounded,
                          accent: accent,
                          size: 88,
                          glow: true,
                        ),
                        const SizedBox(height: 18),
                        if (success) ...[
                          const NcSerpentina(width: 80),
                          const SizedBox(height: 18),
                        ],
                        Semantics(
                          header: true,
                          liveRegion: true,
                          child: Text(
                            success ? '¡Pago confirmado!' : 'El pago no se completó',
                            textAlign: TextAlign.center,
                            style: AppTypography.displayBold(
                                color: nc.textPrimary),
                          ),
                        ),
                        const SizedBox(height: 10),
                        Text(
                          success
                              ? 'Tu orden ${codigoOrden(orderId)} quedó pagada. '
                                  'Te enviamos el comprobante al correo y el '
                                  'artista ya fue notificado.'
                              : _mensajeFallido,
                          textAlign: TextAlign.center,
                          style:
                              AppTypography.bodyMedium(color: nc.textSecondary),
                        ),
                        const SizedBox(height: 26),
                        if (success) ...[
                          NcPrimaryButton(
                            label: 'Ver mis compras',
                            icon: Icons.receipt_long_outlined,
                            onPressed: () =>
                                context.go('/marketplace/purchases'),
                          ),
                          const SizedBox(height: 10),
                          NcSecondaryButton(
                            label: 'Seguir explorando',
                            onPressed: () => context.go('/marketplace'),
                          ),
                        ] else if (pagarAntesDe != null) ...[
                          NcPrimaryButton(
                            label: pagarAntesDe!.isAfter(ahora())
                                ? 'Intentar de nuevo'
                                : 'Ver mis compras',
                            icon: Icons.receipt_long_outlined,
                            // La orden rechazada quedó cancelada; la nueva está en «Mis compras»
                            onPressed: () =>
                                context.go('/marketplace/purchases'),
                          ),
                          const SizedBox(height: 10),
                          NcSecondaryButton(
                            label: 'Volver a la tienda',
                            onPressed: () => context.go('/marketplace'),
                          ),
                        ] else ...[
                          NcPrimaryButton(
                            label: 'Intentar de nuevo',
                            icon: Icons.refresh_rounded,
                            // La orden ya está cancelada: las obras volvieron al
                            // carrito y pagarlas abre una orden nueva.
                            onPressed: () => context.go('/marketplace/cart'),
                          ),
                          const SizedBox(height: 10),
                          NcSecondaryButton(
                            label: 'Volver a la tienda',
                            onPressed: () => context.go('/marketplace'),
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
