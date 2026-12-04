import 'package:flutter/material.dart';

import '../../../../../core/theme/app_typography.dart';
import '../../../../../core/theme/nc_theme.dart';
import '../../../../../core/utils/centavos.dart';
import '../../../../../shared/widgets/design/design.dart';
import '../../../domain/envio_model.dart';
import '../../../domain/reclamo_model.dart';
import 'acento_del_reclamo.dart';
import 'cuenta_del_reembolso.dart';
import 'fotos_del_reclamo.dart';

/// El reclamo del comprador en su pedido (V-0037, F, RF46): qué reportó, en qué va, la razón de la decisión y, si se
/// la piden, la cuenta para el reembolso. Los mismos textos de la web. Se monta solo cuando el envío tiene un reclamo.
class ReclamoDelComprador extends StatelessWidget {
  const ReclamoDelComprador({super.key, required this.envio, required this.onCambio});

  final EnvioModel envio;

  /// Para volver a cargar el pedido.
  final VoidCallback onCambio;

  static String queSigue(ReclamoModel r, String artista) {
    final monto = copDe(r.monto);
    return switch (r.estado) {
      'ABIERTO' => switch (r.motivo) {
          'CANCELAR' => 'Le pedimos a $artista que acepte cancelar tu pedido. Si no responde, la administración decide.',
          'RETRACTO' => r.direccionDeDevolucion.isNotEmpty
              ? 'Devuelve la obra a ${r.direccionDeDevolucion}. El envío de la devolución lo pagas tú. Te devolvemos '
                  '$monto cuando $artista confirme que la recibió.'
              : '$artista nos va a dar la dirección para devolver la obra: te la enviamos apenas la tengamos.',
          _ => 'La administración lo revisa y te avisa la decisión.',
        },
      'POR_REEMBOLSAR' => !r.necesitaCuenta
          ? 'Te devolvemos $monto y te enviamos la referencia.'
          : r.cuenta.isNotEmpty
              ? 'Te devolvemos $monto por transferencia a ${r.cuenta}.'
              : 'Te devolvemos $monto por transferencia: escribe la cuenta donde quieres recibirlo.',
      'REEMBOLSADO' => 'Te devolvimos $monto '
          '${r.medioDelReembolso == 'WOMPI' ? 'por Wompi, al mismo medio con que pagaste' : 'por transferencia'} · '
          'referencia ${r.referencia}.',
      _ => 'La administración lo resolvió a favor de $artista.',
    };
  }

  @override
  Widget build(BuildContext context) {
    final r = envio.reclamo!;
    final nc = context.nc;
    final texto = AppTypography.bodySmall(color: nc.textSecondary);
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(color: nc.bgSubtle, borderRadius: BorderRadius.circular(12)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Text('Reportaste: ${r.motivoEtiqueta}',
                    style: AppTypography.labelSemiBold(color: nc.textPrimary)),
              ),
              const SizedBox(width: 8),
              NcStatusPill(label: r.estadoEtiqueta, accent: acentoDelReclamo(nc, r.estado)),
            ],
          ),
          if (r.descripcion.isNotEmpty) Text(r.descripcion, style: texto),
          FotosDelReclamo(fotos: r.fotos, nombre: 'Tus fotos'),
          const SizedBox(height: 4),
          Text(queSigue(r, envio.artista), style: AppTypography.bodyMedium(color: nc.textPrimary)),
          if (r.razon.isNotEmpty) Text('Razón: ${r.razon}', style: texto),
          if (r.necesitaCuenta && r.cuenta.isEmpty) ...[
            const SizedBox(height: 8),
            CuentaDelReembolso(reclamo: r, onCambio: onCambio),
          ],
        ],
      ),
    );
  }
}
