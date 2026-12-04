import 'package:flutter/material.dart';

import '../../../../../core/theme/app_typography.dart';
import '../../../../../core/theme/nc_theme.dart';
import '../../../../../core/utils/glosario.dart';
import '../../../../../core/utils/money.dart';
import '../../../../../shared/widgets/design/design.dart';
import '../../../domain/fecha_pago.dart';
import '../../../domain/payout_model.dart';

/// Una liquidación en «Mis pagos»: las obras, la orden, lo que le corresponde al artista y su estado.
class LiquidacionCard extends StatelessWidget {
  const LiquidacionCard({super.key, required this.payout});

  final PayoutModel payout;

  @override
  Widget build(BuildContext context) {
    final nc = context.nc;
    final acento = switch (payout.estado) {
      'PAGADA' => nc.successA,
      'ANULADA' => nc.tomateA,
      'RETENIDA' => nc.azulA,
      _ => nc.oroA,
    };
    final detalle = [
      'Orden #${payout.referenciaOrden}',
      if (payout.creadaEl != null) 'vendida el ${fechaDePago(payout.creadaEl!)}',
      if (payout.comision > 0)
        '${formatCOP(payout.bruto)} menos ${payout.comisionPorcentaje.toStringAsFixed(2)} % de comisión',
      if (payout.envio > 0) 'incluye ${formatCOP(payout.envio)} del envío',
    ].join(' · ');
    return NcCard(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Text(payout.obras.join(', '),
                    style: AppTypography.displaySemiBold(color: nc.textPrimary)),
              ),
              const SizedBox(width: 12),
              Text(formatCOP(payout.neto), style: AppTypography.displaySemiBold(color: nc.textPrimary)),
            ],
          ),
          const SizedBox(height: 6),
          Text(detalle, style: AppTypography.bodySmall(color: nc.textSecondary)),
          if (payout.motivoRetencion.isNotEmpty) ...[
            const SizedBox(height: 4),
            Text(payout.motivoRetencion, style: AppTypography.bodySmall(color: nc.textSecondary)),
          ],
          if (payout.estado == 'PAGADA' && payout.pagadaEl != null) ...[
            const SizedBox(height: 4),
            Text(
              'Te pagamos el ${fechaDePago(payout.pagadaEl!)} · referencia ${payout.referenciaTransferencia}',
              style: AppTypography.bodySmall(color: nc.textSecondary),
            ),
          ],
          const SizedBox(height: 10),
          NcStatusPill(label: Glosario.liquidacionEtiqueta(payout.estado), accent: acento),
        ],
      ),
    );
  }
}
