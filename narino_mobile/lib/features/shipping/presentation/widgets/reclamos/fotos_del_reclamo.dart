import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';

import '../../../../../core/theme/app_typography.dart';
import '../../../../../core/theme/nc_theme.dart';
import '../../../../artworks/presentation/screens/artwork_detail_screen/zoom_gallery.dart';
import '../enlace_seguro.dart';

/// Las fotos de un reclamo, en miniaturas de 64 px como en la web: cada una se abre completa en el visor de la app,
/// donde se puede ampliar y pasar a las otras. Solo enlaces http(s), como en la web.
class FotosDelReclamo extends StatelessWidget {
  const FotosDelReclamo({super.key, required this.fotos, required this.nombre});

  final List<String> fotos;

  /// «Fotos del comprador», «Tus fotos»…
  final String nombre;

  static const lado = 64.0;
  static const _radio = 14.0;

  static Future<void> _ver(BuildContext context, List<String> fotos, int inicial) async {
    final paginas = PageController(initialPage: inicial);
    await showDialog<void>(
      context: context,
      barrierColor: Colors.black,
      builder: (_) => ZoomGallery(images: fotos, controller: paginas, initialIndex: inicial, onPageChanged: (_) {}),
    );
    paginas.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final enlaces = [for (final f in fotos) enlaceSeguro(f)].whereType<Uri>().map((u) => u.toString()).toList();
    if (enlaces.isEmpty) return const SizedBox.shrink();
    final nc = context.nc;
    final respaldo = ColoredBox(
      color: nc.bgSubtle,
      child: Center(child: Icon(Icons.image_outlined, color: nc.textSecondary)),
    );
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('$nombre:', style: AppTypography.bodySmall(color: nc.textSecondary)),
          const SizedBox(height: 6),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final (i, enlace) in enlaces.indexed)
                Semantics(
                  label: '$nombre: foto ${i + 1}',
                  button: true,
                  excludeSemantics: true,
                  child: Material(
                    color: Colors.transparent,
                    shape: RoundedRectangleBorder(
                      side: BorderSide(color: nc.border),
                      borderRadius: BorderRadius.circular(_radio),
                    ),
                    clipBehavior: Clip.antiAlias,
                    child: InkWell(
                      onTap: () => _ver(context, enlaces, i),
                      child: SizedBox.square(
                        dimension: lado,
                        child: CachedNetworkImage(
                          imageUrl: enlace,
                          fit: BoxFit.cover,
                          placeholder: (_, __) => respaldo,
                          errorWidget: (_, __, ___) => respaldo,
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }
}
