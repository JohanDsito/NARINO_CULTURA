import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';

import '../../../../core/theme/nc_theme.dart';
import '../../domain/portfolio_item_model.dart';

/// Miniatura de un elemento de «Fotos y videos»: la foto, o un recuadro con el ícono de reproducir si es un video.
class PortafolioMiniatura extends StatelessWidget {
  const PortafolioMiniatura({super.key, required this.item});

  final PortfolioItemModel item;

  @override
  Widget build(BuildContext context) {
    final nc = context.nc;
    final respaldo = ColoredBox(
      color: nc.catalogo.tint,
      child: Center(
        child: Icon(
          item.esVideo
              ? Icons.play_circle_outline_rounded
              : Icons.image_outlined,
          color: nc.catalogo.ink,
          size: 36,
        ),
      ),
    );
    if (item.esVideo || item.url.isEmpty) return respaldo;
    return CachedNetworkImage(
      imageUrl: item.url,
      fit: BoxFit.cover,
      errorWidget: (_, __, ___) => respaldo,
    );
  }
}
