import 'package:flutter/material.dart';

import '../../../../../core/theme/app_typography.dart';
import '../../../../../core/theme/nc_theme.dart';
import '../../../../../shared/widgets/design/design.dart';

/// La descripción que sugirió la IA, solo para el artista de la obra (#S2).
/// Nunca reemplaza sola la suya: la lee marcada como sugerida y decide si la
/// usa o la descarta. En público la obra muestra solo la del artista.
class SugerenciaIa extends StatelessWidget {
  const SugerenciaIa({
    super.key,
    required this.texto,
    required this.ocupado,
    required this.onUsar,
    required this.onDescartar,
  });

  final String texto;
  final bool ocupado;
  final VoidCallback onUsar;
  final VoidCallback onDescartar;

  @override
  Widget build(BuildContext context) {
    final nc = context.nc;
    return Semantics(
      container: true,
      label: 'Descripción sugerida con IA',
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: nc.magentaA.tint,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: nc.magentaA.ink.withValues(alpha: 0.4)),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(Icons.auto_awesome_outlined,
                    size: 16, color: nc.magentaA.ink),
                const SizedBox(width: 6),
                Flexible(
                  child: Text(
                    'Sugerida con IA · solo tú la ves',
                    style: AppTypography.labelSemiBold(color: nc.magentaA.ink),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            Text(texto,
                style: AppTypography.bodyLarge(color: nc.textPrimary)
                    .copyWith(fontSize: 15)),
            const SizedBox(height: 8),
            Text('Revísala antes de usarla: la IA puede equivocarse.',
                style: AppTypography.caption(color: nc.textMuted)),
            const SizedBox(height: 14),
            NcPrimaryButton(
              label: 'Usar esta descripción',
              onPressed: ocupado ? null : onUsar,
            ),
            const SizedBox(height: 8),
            NcSecondaryButton(
              label: 'Descartar',
              onPressed: ocupado ? null : onDescartar,
            ),
          ],
        ),
      ),
    );
  }
}
