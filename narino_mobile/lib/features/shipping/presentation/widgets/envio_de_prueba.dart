import 'package:flutter/material.dart';

import '../../../../core/theme/app_typography.dart';
import '../../../../core/theme/nc_theme.dart';
import '../../../../core/utils/glosario.dart';
import '../../../../shared/widgets/design/design.dart';
import '../../domain/envio_model.dart';

/// La entrega de una compra de prueba del piloto (V-0037, I): no se entrega nada, así que no lleva plazo, punto de
/// entrega, código, «Recibí mi obra» ni «Tengo un problema».
class EnvioDePrueba extends StatelessWidget {
  const EnvioDePrueba({super.key, required this.envio});

  final EnvioModel envio;

  @override
  Widget build(BuildContext context) {
    final nc = context.nc;
    return NcCard(
      padding: const EdgeInsets.all(14),
      gradientBorder: false,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(envio.artista, style: AppTypography.labelSemiBold(color: nc.textPrimary)),
          const SizedBox(height: 4),
          Text(TextosEntrega.obraDePrueba, style: AppTypography.bodySmall(color: nc.textSecondary)),
        ],
      ),
    );
  }
}
