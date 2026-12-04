import 'package:flutter/material.dart';

import '../../../../../core/theme/app_typography.dart';
import '../../../../../core/theme/nc_theme.dart';
import '../../../../../shared/widgets/design/design.dart';

/// "Oficios y servicios" del perfil público (RF41), como etiquetas.
class ArtistOficios extends StatelessWidget {
  const ArtistOficios({super.key, required this.oficios});

  final List<String> oficios;

  @override
  Widget build(BuildContext context) {
    final nc = context.nc;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('Oficios y servicios',
            style: AppTypography.displaySemiBold(color: nc.textPrimary)),
        const SizedBox(height: 8),
        Wrap(
          spacing: 6,
          runSpacing: 6,
          children: [
            for (final o in oficios) NcStatusPill(label: o, accent: nc.naranjaA),
          ],
        ),
      ],
    );
  }
}
