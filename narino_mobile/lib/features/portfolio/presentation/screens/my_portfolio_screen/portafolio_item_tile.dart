import 'package:flutter/material.dart';

import '../../../../../core/theme/app_typography.dart';
import '../../../../../core/theme/nc_theme.dart';
import '../../../../../shared/widgets/design/design.dart';
import '../../../../../shared/widgets/menu_editar_borrar.dart';
import '../../../domain/portfolio_item_model.dart';
import '../../widgets/portafolio_miniatura.dart';

/// Un elemento de «Fotos y videos» propio: subirlo o bajarlo en el orden, editarlo o borrarlo. [onSubir] y
/// [onBajar] son `null` cuando no se puede mover hacia ese lado (o mientras hay algo en curso).
class PortafolioItemTile extends StatelessWidget {
  const PortafolioItemTile({
    super.key,
    required this.item,
    required this.onSubir,
    required this.onBajar,
    required this.onEditar,
    required this.onBorrar,
  });

  final PortfolioItemModel item;
  final VoidCallback? onSubir;
  final VoidCallback? onBajar;
  final VoidCallback onEditar;
  final VoidCallback onBorrar;

  @override
  Widget build(BuildContext context) {
    final nc = context.nc;
    return NcCard(
      padding: const EdgeInsets.all(12),
      gradientBorder: false,
      child: Row(
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(14),
            child: SizedBox(
                width: 64, height: 64, child: PortafolioMiniatura(item: item)),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(item.titulo,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: AppTypography.labelSemiBold(color: nc.textPrimary)),
                Text(item.tipo,
                    style: AppTypography.bodySmall(color: nc.catalogo.ink)),
                if (item.descripcion.isNotEmpty)
                  Text(item.descripcion,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: AppTypography.bodySmall(color: nc.textSecondary)),
              ],
            ),
          ),
          Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              IconButton(
                tooltip: 'Subir «${item.titulo}»',
                icon: const Icon(Icons.keyboard_arrow_up_rounded),
                onPressed: onSubir,
              ),
              IconButton(
                tooltip: 'Bajar «${item.titulo}»',
                icon: const Icon(Icons.keyboard_arrow_down_rounded),
                onPressed: onBajar,
              ),
            ],
          ),
          MenuEditarBorrar(
            tooltip: 'Opciones de «${item.titulo}»',
            onEditar: onEditar,
            onBorrar: onBorrar,
          ),
        ],
      ),
    );
  }
}
