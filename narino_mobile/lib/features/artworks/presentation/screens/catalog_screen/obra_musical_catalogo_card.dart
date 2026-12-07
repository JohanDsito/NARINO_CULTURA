import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../../core/theme/app_typography.dart';
import '../../../../../core/theme/nc_theme.dart';
import '../../../../musicians/domain/obra_musical_catalogo.dart';
import '../../../../musicians/presentation/providers/vistas_obra_provider.dart';
import '../../../../musicians/presentation/screens/musician_detail_screen/musical_work_card.dart';
import '../../../../payouts/domain/fecha_pago.dart';

/// Una obra del catálogo de música: quién la hizo (lleva a su perfil) y cuándo llegó, y la tarjeta de la obra con
/// sus enlaces para escucharla, la misma del perfil del músico.
class ObraMusicalCatalogoCard extends ConsumerWidget {
  const ObraMusicalCatalogoCard({super.key, required this.item});

  final ObraMusicalCatalogo item;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final nc = context.nc;
    final foto = item.musicianImageUrl;
    final inicial = item.musicianName.isNotEmpty
        ? item.musicianName.characters.first.toUpperCase()
        : '♪';
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Semantics(
          button: true,
          label: 'Ver el perfil de ${item.musicianName}',
          excludeSemantics: true,
          child: InkWell(
            borderRadius: BorderRadius.circular(12),
            onTap: () => context.push('/musicians/${item.musicianSlug}'),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(4, 4, 4, 8),
              child: Row(
                children: [
                  CircleAvatar(
                    radius: 14,
                    backgroundColor: nc.musica.tint,
                    foregroundImage:
                        foto != null ? CachedNetworkImageProvider(foto) : null,
                    child: Text(inicial,
                        style: AppTypography.labelMedium(color: nc.musica.ink)),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      item.musicianName,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppTypography.labelSemiBold(color: nc.musica.ink),
                    ),
                  ),
                  Text(
                    fechaDePago(item.obra.createdAt.toLocal()),
                    style: AppTypography.bodySmall(color: nc.textMuted),
                  ),
                ],
              ),
            ),
          ),
        ),
        MusicalWorkCard(
          obra: item.obra,
          onAbrir: () =>
              ref.read(contadorVistasObraProvider).contar(item.obra.id),
        ),
      ],
    );
  }
}
