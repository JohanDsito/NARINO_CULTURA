import '../../../../../core/utils/money.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import '../../../../../core/theme/app_typography.dart';
import '../../../../../core/theme/nc_theme.dart';
import '../../../../../core/utils/glosario.dart';
import '../../../../../shared/widgets/design/design.dart';
import '../../../domain/artwork_model.dart';
import 'my_artwork_menu.dart';
import '../../widgets/obra_ui/acento_estado_obra.dart';

/// Tarjeta de una obra propia con menú de acciones (editar, subastar,
/// eliminar). Subastar solo aplica a obras disponibles; eliminar, a disponibles e
/// inactivas.
class MyArtworkCard extends StatelessWidget {
  const MyArtworkCard({
    super.key,
    required this.artwork,
    required this.onEdit,
    required this.onAuction,
    required this.onDelete,
  });

  final ArtworkModel artwork;
  final VoidCallback onEdit;
  final VoidCallback onAuction;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final nc = context.nc;
    final image = artwork.imagenes.isNotEmpty ? artwork.imagenes.first : null;
    final puedeSubastar = artwork.estado == 'disponible';
    final puedeEliminar = puedeSubastar || artwork.estado == 'inactiva';
    final String label = Glosario.obraEtiqueta(artwork.estado);
    final NcAccent accent = acentoEstadoObra(nc, artwork.estado);

    final fallback = DecoratedBox(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [nc.magentaA.tint, nc.naranjaA.tint],
        ),
      ),
      child: Center(
          child:
              Icon(Icons.palette_outlined, color: nc.catalogo.ink, size: 30)),
    );

    return NcPressable(
      onTap: () => context.push('/artworks/${artwork.id}'),
      pressedScale: 0.97,
      semanticLabel: '${artwork.titulo}, $label',
      child: Container(
        decoration: BoxDecoration(
          color: nc.bgCard,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: nc.border),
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
                      placeholder: (_, __) => fallback,
                      errorWidget: (_, __, ___) => fallback,
                    )
                  else
                    fallback,
                  Positioned(
                    left: 10,
                    top: 10,
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 10, vertical: 4),
                      decoration: BoxDecoration(
                        color: accent.fill,
                        borderRadius: BorderRadius.circular(99),
                      ),
                      child: Text(label,
                          style: AppTypography.caption(color: accent.onFill)
                              .copyWith(fontWeight: FontWeight.w700)),
                    ),
                  ),
                  Positioned(
                    right: 6,
                    top: 6,
                    child: MyArtworkMenu(
                      puedeSubastar: puedeSubastar,
                      puedeEliminar: puedeEliminar,
                      onEdit: onEdit,
                      onAuction: onAuction,
                      onDelete: onDelete,
                    ),
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 10, 12, 12),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(artwork.titulo,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppTypography.labelSemiBold(color: nc.textPrimary)
                          .copyWith(fontSize: 14)),
                  const SizedBox(height: 2),
                  Row(
                    children: [
                      Icon(Icons.visibility_outlined,
                          size: 13, color: nc.textMuted),
                      const SizedBox(width: 4),
                      Text('${artwork.viewsCount}',
                          style:
                              AppTypography.bodySmall(color: nc.textSecondary)),
                    ],
                  ),
                  const SizedBox(height: 6),
                  Text(
                    artwork.precio != null
                        ? formatCOP(artwork.precio!)
                        : 'En exhibición',
                    style: artwork.precio != null
                        ? AppTypography.labelSemiBold(color: nc.tienda.ink)
                            .copyWith(fontWeight: FontWeight.w800, fontSize: 14)
                        : AppTypography.bodySmall(color: nc.textMuted),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
