import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../../../core/theme/app_typography.dart';
import '../../../../../core/theme/nc_theme.dart';
import '../../../domain/colaborador_taller.dart';

/// "Colaboradores del taller" en el perfil público (RF41). Quien tiene perfil público lleva a él.
class ArtistColaboradores extends StatelessWidget {
  const ArtistColaboradores({super.key, required this.colaboradores});

  final List<ColaboradorTaller> colaboradores;

  @override
  Widget build(BuildContext context) {
    final nc = context.nc;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('Colaboradores del taller',
            style: AppTypography.displaySemiBold(color: nc.textPrimary)),
        for (final c in colaboradores)
          ListTile(
            contentPadding: EdgeInsets.zero,
            leading: Icon(Icons.person_outline_rounded, color: nc.textSecondary),
            title: Text(c.nombre),
            subtitle: Text(c.oficio),
            trailing: c.artistaSlug == null ? null : const Icon(Icons.chevron_right_rounded),
            onTap: c.artistaSlug == null ? null : () => context.push('/artistas/${c.artistaSlug}'),
          ),
      ],
    );
  }
}
