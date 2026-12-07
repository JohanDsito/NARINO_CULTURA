import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../../core/theme/app_typography.dart';
import '../../../../../core/theme/nc_theme.dart';
import '../../../../../shared/widgets/design/design.dart';
import '../../../../artworks/presentation/providers/artwork_provider.dart';
import '../../../../artworks/presentation/screens/catalog_screen/artwork_card.dart';

/// Las obras de arte de quien también es artista, debajo de sus obras musicales. No aparece si no tiene ninguna.
class MusicianArtworksSection extends ConsumerWidget {
  const MusicianArtworksSection({super.key, required this.slug});

  /// Slug de su perfil de artista.
  final String slug;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final nc = context.nc;
    final obras = ref.watch(artistArtworksProvider(slug)).valueOrNull ?? const [];
    if (obras.isEmpty) return const SizedBox.shrink();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SizedBox(height: 24),
        Text('Obras de arte', style: AppTypography.displayBold(color: nc.textPrimary)),
        const SizedBox(height: 12),
        GridView.builder(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          padding: EdgeInsets.zero,
          gridDelegate: ncArtworkGridDelegate,
          itemCount: obras.length,
          itemBuilder: (_, i) => CatalogArtworkCard(artwork: obras[i]),
        ),
      ],
    );
  }
}
