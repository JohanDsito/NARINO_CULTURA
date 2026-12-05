import '../../../../../core/utils/money.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../../../core/theme/app_typography.dart';
import '../../../../../core/theme/nc_theme.dart';
import '../../../../../core/utils/glosario.dart';
import '../../../../../shared/widgets/design/design.dart';
import '../../../domain/artwork_model.dart';
import 'artwork_favorite_button.dart';
import '../../widgets/obra_ui/acento_estado_obra.dart';

/// Tarjeta de obra del catálogo: imagen protagonista, insignia de estado,
/// corazón de favorito en vidrio y precio en naranja.
class CatalogArtworkCard extends ConsumerWidget {
  const CatalogArtworkCard({super.key, required this.artwork});

  final ArtworkModel artwork;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final nc = context.nc;
    final image = artwork.imagenes.isNotEmpty ? artwork.imagenes.first : null;

    final fallback = DecoratedBox(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [nc.magentaA.tint, nc.naranjaA.tint],
        ),
      ),
      child: Center(
        child: Icon(Icons.palette_outlined, color: nc.catalogo.ink, size: 30),
      ),
    );

    // En el catálogo solo llevan insignia los estados que cambian lo que se puede hacer con la obra
    final NcAccent? badgeAccent = const {'en_subasta', 'vendida'}.contains(artwork.estado)
        ? acentoEstadoObra(nc, artwork.estado)
        : null;
    final String? badge =
        badgeAccent == null ? null : Glosario.obraEtiqueta(artwork.estado);

    return NcPressable(
      onTap: () => context.push('/artworks/${artwork.id}'),
      pressedScale: 0.97,
      semanticLabel: '${artwork.titulo}, de ${artwork.artistaNombre}'
          '${artwork.precio != null ? ', ${formatCOP(artwork.precio!)}' : ''}'
          '${badge != null ? ', $badge' : ''}',
      child: Container(
        decoration: BoxDecoration(
          color: nc.bgCard,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: nc.border),
          boxShadow: nc.isDark ? nc.shadow : null,
        ),
        clipBehavior: Clip.antiAlias,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Expanded(
              child: Stack(
                fit: StackFit.expand,
                children: [
                  if (image != null)
                    CachedNetworkImage(
                      imageUrl: image,
                      // La obra completa, sin recortar: lo que sobra queda con el fondo suave
                      imageBuilder: (_, img) => DecoratedBox(
                        decoration: BoxDecoration(
                          color: nc.bgSubtle,
                          image: DecorationImage(image: img, fit: BoxFit.contain),
                        ),
                      ),
                      // Decodifica a tamaño de tarjeta, no la foto completa:
                      // con cientos de obras la memoria no se dispara.
                      memCacheWidth: 480,
                      placeholder: (_, __) => fallback,
                      errorWidget: (_, __, ___) => fallback,
                    )
                  else
                    fallback,
                  if (badge != null)
                    // Ya está en la etiqueta de la tarjeta.
                    Positioned(
                      left: 10,
                      top: 10,
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 10, vertical: 4),
                        decoration: BoxDecoration(
                          color: badgeAccent!.fill,
                          borderRadius: BorderRadius.circular(99),
                        ),
                        child: ExcludeSemantics(
                          child: Text(
                            badge,
                            style:
                                AppTypography.caption(color: badgeAccent.onFill)
                                    .copyWith(fontWeight: FontWeight.w700),
                          ),
                        ),
                      ),
                    ),
                  Positioned(
                    // 4 + (48 − 40) / 2 = 8: el corazón se ve donde estaba.
                    right: 4,
                    top: 4,
                    child: ArtworkFavoriteButton(artwork: artwork),
                  ),
                ],
              ),
            ),
            // Título, artista y precio ya van en la etiqueta de la tarjeta:
            // sin esto TalkBack los leía dos veces.
            ExcludeSemantics(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(12, 10, 12, 12),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      artwork.titulo,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppTypography.labelSemiBold(color: nc.textPrimary)
                          .copyWith(fontSize: 14),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      artwork.artistaNombre,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppTypography.bodySmall(color: nc.textSecondary),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      artwork.precio != null
                          ? formatCOP(artwork.precio!)
                          : 'En exhibición',
                      maxLines: 1,
                      style: artwork.precio != null
                          ? AppTypography.labelSemiBold(color: nc.tienda.ink)
                              .copyWith(
                                  fontWeight: FontWeight.w800, fontSize: 14)
                          : AppTypography.bodySmall(color: nc.textMuted),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
