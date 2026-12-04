import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../../../core/theme/app_typography.dart';
import '../../../../../core/theme/nc_theme.dart';
import '../../../../../core/utils/glosario.dart';
import '../../../../../shared/widgets/design/design.dart';
import '../../../../musicians/presentation/screens/musician_detail_screen/musical_work_card.dart';
import '../../../../musicians/presentation/widgets/musica_ui.dart';
import '../../../domain/musica_recomendada.dart';

/// Un tema de «Música recomendada para ti» (V-0033): la misma tarjeta del detalle del músico, con sus enlaces para
/// escucharlo o verlo, y debajo el músico (lleva a su perfil), sus géneros, el motivo y «Seguir».
class MusicaRecomendadaTile extends StatelessWidget {
  const MusicaRecomendadaTile({super.key, required this.recomendada});

  final MusicaRecomendada recomendada;

  static const ancho = 290.0;

  @override
  Widget build(BuildContext context) {
    final nc = context.nc;
    final m = recomendada.musico;
    return SizedBox(
      width: ancho,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          MusicalWorkCard(obra: recomendada.tema),
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Semantics(
                      link: true,
                      label: 'Perfil de ${m.name}',
                      excludeSemantics: true,
                      child: NcPressable(
                        onTap: () => context.push('/musicians/${m.slug}'),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(vertical: 4),
                          child: Text(m.name,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: AppTypography.labelSemiBold(
                                  color: nc.musica.ink)),
                        ),
                      ),
                    ),
                    if (m.genres.isNotEmpty)
                      Text(m.genres.join(' · '),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style:
                              AppTypography.caption(color: nc.textSecondary)),
                    Text(Glosario.motivoRecomendacion(recomendada.motivo),
                        style: AppTypography.caption(color: nc.textSecondary)),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              SeguirButton(musician: m, compact: true),
            ],
          ),
        ],
      ),
    );
  }
}
