import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../../../core/theme/app_typography.dart';
import '../../../../../core/theme/nc_theme.dart';
import '../../../../../core/utils/glosario.dart';
import '../../../../../shared/widgets/design/design.dart';
import '../../../../events/presentation/widgets/eventos_ui.dart';
import '../../../domain/evento_recomendado.dart';

/// Un evento recomendado (RF31): nombre, fecha y motivo; abre el detalle.
class RecommendedEventTile extends StatelessWidget {
  const RecommendedEventTile({super.key, required this.recomendado});

  final EventoRecomendado recomendado;

  @override
  Widget build(BuildContext context) {
    final nc = context.nc;
    final evento = recomendado.evento;
    return NcCard(
      onTap: () => context.push('/events/${evento.id}'),
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            fechaLarga(evento),
            style: AppTypography.caption(color: nc.textSecondary),
          ),
          const SizedBox(height: 4),
          Text(
            evento.nombre,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: AppTypography.labelSemiBold(color: nc.textPrimary),
          ),
          const SizedBox(height: 4),
          Text(
            Glosario.motivoRecomendacion(recomendado.motivo),
            style: AppTypography.caption(color: nc.catalogo.ink),
          ),
        ],
      ),
    );
  }
}
