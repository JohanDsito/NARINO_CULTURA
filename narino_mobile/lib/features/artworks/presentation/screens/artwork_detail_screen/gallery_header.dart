import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';

import '../../../../../shared/widgets/design/nc_foto_completa.dart';
import '../../../domain/artwork_model.dart';
import 'image_empty.dart';
import 'image_error.dart';
import 'image_placeholder.dart';
import 'page_dots.dart';
import 'zoom_button.dart';

// ─── Galería de imágenes en AppBar ────────────────────────────────────────────

class GalleryHeader extends StatelessWidget {
  const GalleryHeader({
    super.key,
    required this.artwork,
    required this.imagenActiva,
    required this.onTap,
    required this.onDotTap,
  });

  final ArtworkModel artwork;
  final int imagenActiva;
  final VoidCallback onTap;
  final ValueChanged<int> onDotTap;

  @override
  Widget build(BuildContext context) {
    final imagenes = artwork.imagenes;

    return Stack(
      fit: StackFit.expand,
      children: [
        // Para TalkBack es la imagen de la obra, no un botón sin nombre (MO-ACC-02). Verla en grande lo ofrece el
        // botón de zoom, así que el toque de aquí no se repite en la accesibilidad.
        Semantics(
          image: imagenes.isNotEmpty,
          label: imagenes.isNotEmpty
              ? 'Imagen de «${artwork.titulo}»'
              : '«${artwork.titulo}» no tiene imágenes',
          excludeSemantics: true,
          child: GestureDetector(
            onTap: onTap,
            child: imagenes.isNotEmpty
                ? AnimatedSwitcher(
                    duration: const Duration(milliseconds: 300),
                    child: CachedNetworkImage(
                      key: ValueKey(imagenes[imagenActiva]),
                      imageUrl: imagenes[imagenActiva],
                      // La obra completa, sin recortar, sobre la misma foto desenfocada (7-dic)
                      imageBuilder: (_, img) => NcFotoCompleta(imagen: img),
                      placeholder: (_, __) => const ImagePlaceholder(),
                      errorWidget: (_, __, ___) => const ImageError(),
                    ),
                  )
                : const ImageEmpty(),
          ),
        ),

        // Gradiente superior e inferior
        const DecoratedBox(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [Color(0xCC000000), Color(0x00000000), Color(0xBB000000)],
              stops: [0, 0.4, 1],
            ),
          ),
        ),

        // Botón "Ver en zoom"
        Positioned(
          // El área táctil de 48 deja el chip (30 de alto) 9 más adentro: se compensa para que no se mueva
          right: 14,
          bottom: imagenes.length > 1 ? 53 : 29,
          child: ZoomButton(onTap: onTap),
        ),

        // Indicador de páginas
        if (imagenes.length > 1)
          Positioned(
            bottom: 38,
            left: 0,
            right: 0,
            child: PageDots(
              count: imagenes.length,
              activeIndex: imagenActiva,
              onTap: onDotTap,
            ),
          ),
      ],
    );
  }
}
