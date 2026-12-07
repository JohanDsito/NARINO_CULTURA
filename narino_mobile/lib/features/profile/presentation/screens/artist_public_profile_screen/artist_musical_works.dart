import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../../core/theme/app_typography.dart';
import '../../../../../core/theme/nc_theme.dart';
import '../../../../musicians/presentation/providers/musician_provider.dart';
import '../../../../musicians/presentation/providers/vistas_obra_provider.dart';
import '../../../../musicians/presentation/screens/musician_detail_screen/musical_work_card.dart';

/// Las obras musicales de quien también es músico, debajo de sus obras de arte. No aparece si no tiene ninguna.
class ArtistMusicalWorks extends ConsumerWidget {
  const ArtistMusicalWorks({super.key, required this.slug});

  /// Slug de su perfil de músico.
  final String slug;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final nc = context.nc;
    final obras = ref.watch(musicianWorksProvider(slug)).valueOrNull ?? const [];
    if (obras.isEmpty) return const SizedBox.shrink();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SizedBox(height: 26),
        Text('Obras musicales', style: AppTypography.displayBold(color: nc.textPrimary)),
        for (final obra in obras) ...[
          const SizedBox(height: 12),
          MusicalWorkCard(
            obra: obra,
            onAbrir: () => ref.read(contadorVistasObraProvider).contar(obra.id),
          ),
        ],
      ],
    );
  }
}
