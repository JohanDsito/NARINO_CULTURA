import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import '../../../../../core/theme/nc_theme.dart';
import '../../../../../shared/widgets/design/nc_foto_completa.dart';

/// Imagen de la obra subastada con respaldo dorado.
class SubastaImage extends StatelessWidget {
  const SubastaImage({super.key, required this.url});

  final String? url;

  @override
  Widget build(BuildContext context) {
    final nc = context.nc;
    final fallback = DecoratedBox(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [nc.oroA.tint, nc.tomateA.tint],
        ),
      ),
      child: Center(
        child: Icon(Icons.gavel_rounded, size: 40, color: nc.subastas.ink),
      ),
    );
    if (url == null || url!.isEmpty) return fallback;
    return CachedNetworkImage(
      imageUrl: url!,
      // La obra completa, sin recortar, sobre la misma foto desenfocada (7-dic, como en la web)
      imageBuilder: (_, img) => NcFotoCompleta(imagen: img),
      placeholder: (_, __) => fallback,
      errorWidget: (_, __, ___) => fallback,
    );
  }
}
