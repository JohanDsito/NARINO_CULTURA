import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../../core/utils/glosario.dart';
import '../../../../../shared/widgets/design/design.dart';
import '../../../../auth/domain/auth_state.dart';
import '../../../../auth/presentation/providers/auth_provider.dart';
import '../home_screen.dart';
import 'featured_artwork_tile.dart';
import 'recommended_event_tile.dart';

/// RF31: obras y eventos recomendados en Inicio. Con sesión, según los
/// artistas que la persona sigue y sus categorías de interés; sin sesión, lo
/// popular de la semana. Si la consulta falla o no hay nada, no se muestra.
class RecommendedStrip extends ConsumerWidget {
  const RecommendedStrip({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final data = ref.watch(homeRecommendationsProvider).valueOrNull;
    if (data == null || data.vacio) return const SizedBox.shrink();
    final conSesion =
        ref.watch(authProvider.select((s) => s.status)) == AuthStatus.authenticated;

    return Padding(
      padding: const EdgeInsets.only(bottom: 44),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          NcSectionHeader(
            title: conSesion ? 'Recomendado para ti' : 'Populares esta semana',
          ),
          if (data.obras.isNotEmpty) ...[
            const SizedBox(height: 12),
            SizedBox(
              height: 252,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.symmetric(horizontal: 20),
                itemCount: data.obras.length,
                separatorBuilder: (_, __) => const SizedBox(width: 14),
                itemBuilder: (_, i) => FeaturedArtworkTile(
                  artwork: data.obras[i].obra,
                  motivo: Glosario.motivoRecomendacion(data.obras[i].motivo),
                ),
              ),
            ),
          ],
          for (final e in data.eventos)
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 12, 20, 0),
              child: RecommendedEventTile(recomendado: e),
            ),
        ],
      ),
    );
  }
}
