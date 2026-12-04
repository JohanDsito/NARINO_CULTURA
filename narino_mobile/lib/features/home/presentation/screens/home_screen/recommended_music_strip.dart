import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../../shared/widgets/design/design.dart';
import '../../../../auth/domain/auth_state.dart';
import '../../../../auth/presentation/providers/auth_provider.dart';
import '../home_screen.dart';
import 'musica_recomendada_tile.dart';

/// «Música recomendada para ti» (V-0033), al mismo nivel que las obras recomendadas: los temas de los músicos que la
/// persona sigue, de sus géneros y, para completar, lo nuevo y lo más seguido. Sale de la misma consulta de
/// recomendaciones, así que no pide nada más. Si no hay música o la consulta falla, no se muestra.
class RecommendedMusicStrip extends ConsumerWidget {
  const RecommendedMusicStrip({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final musica = ref.watch(homeRecommendationsProvider).valueOrNull?.musica ?? const [];
    if (musica.isEmpty) return const SizedBox.shrink();
    final conSesion = ref.watch(authProvider.select((s) => s.status)) == AuthStatus.authenticated;

    return Padding(
      padding: const EdgeInsets.only(bottom: 44),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          NcSectionHeader(title: conSesion ? 'Música recomendada para ti' : 'Música nueva y lo más seguido'),
          const SizedBox(height: 12),
          // Fila desplazable que toma el alto de la tarjeta más alta: los temas tienen más o menos enlaces
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 20),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                for (final (i, m) in musica.indexed) ...[
                  if (i > 0) const SizedBox(width: 14),
                  MusicaRecomendadaTile(recomendada: m),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}
