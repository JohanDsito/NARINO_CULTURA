import 'package:flutter/material.dart';

import '../../../../core/theme/app_typography.dart';
import '../../../../core/theme/nc_theme.dart';
import '../../../../core/utils/centavos.dart';
import '../../../../core/utils/glosario.dart';
import '../../../../shared/widgets/design/design.dart';
import '../../domain/cotizacion_model.dart';

/// Obras, envío y total. Sin una forma de entrega para cada artista, lo pide.
class ResumenDeEntrega extends StatelessWidget {
  const ResumenDeEntrega({super.key, required this.totales});

  final TotalesEntrega? totales;

  @override
  Widget build(BuildContext context) {
    final nc = context.nc;
    final t = totales;
    Widget fila(String etiqueta, String valor, {bool total = false}) => Padding(
          padding: const EdgeInsets.symmetric(vertical: 3),
          child: Row(
            children: [
              Text(etiqueta,
                  style: total
                      ? AppTypography.labelSemiBold(color: nc.textPrimary)
                      : AppTypography.bodyMedium(color: nc.textSecondary)),
              const Spacer(),
              Text(valor,
                  style: total
                      ? AppTypography.price(color: nc.tienda.ink)
                      : AppTypography.bodyMedium(color: nc.textPrimary)),
            ],
          ),
        );
    return NcCard(
      padding: const EdgeInsets.all(16),
      child: t == null
          ? Text('Elige cómo recibir las obras de cada artista.',
              style: AppTypography.bodyMedium(color: nc.textSecondary))
          : Column(
              children: [
                fila('Obras', copDe(t.obras)),
                fila('Envío', t.envio == 0 ? TextosEntrega.gratis : copDe(t.envio)),
                Divider(height: 20, color: nc.border),
                fila('Total', copDe(t.total), total: true),
              ],
            ),
    );
  }
}
