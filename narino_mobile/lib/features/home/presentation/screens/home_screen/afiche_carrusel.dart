import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../../../core/theme/app_typography.dart';
import '../../../../../shared/widgets/design/nc_foto_completa.dart';
import '../../../../events/domain/event_model.dart';
import '../../../../events/presentation/widgets/eventos_ui.dart';
import 'hero_image.dart';

/// Un afiche del carrusel: completo, con el nombre y la fecha del evento abajo; al tocarlo abre el evento.
class AficheCarrusel extends StatelessWidget {
  const AficheCarrusel({super.key, required this.evento, required this.posicion});

  final EventModel evento;
  final String posicion;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: '${evento.nombre}, ${fechaLarga(evento)} ($posicion)',
      excludeSemantics: true,
      child: GestureDetector(
        onTap: () => context.push('/events/${evento.id}'),
        child: Stack(
          fit: StackFit.expand,
          children: [
            CachedNetworkImage(
              imageUrl: evento.flyerUrl!,
              imageBuilder: (_, img) => NcFotoCompleta(
                imagen: img,
                margen: const EdgeInsets.fromLTRB(12, 12, 12, kPieObraDestacada),
              ),
              placeholder: (_, __) => const SizedBox.shrink(),
              errorWidget: (_, __, ___) => const SizedBox.shrink(),
            ),
            const DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [Colors.transparent, Color(0xCC000000)],
                  stops: [0.7, 1],
                ),
              ),
            ),
            Positioned(
              left: 18,
              right: 18,
              bottom: 24,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    evento.nombre,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppTypography.displaySemiBold(color: Colors.white),
                  ),
                  Text(
                    fechaLarga(evento),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppTypography.bodySmall(color: Colors.white70),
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
