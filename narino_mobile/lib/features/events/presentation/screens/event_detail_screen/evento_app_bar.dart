import 'dart:ui' show ImageFilter;

import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';

import '../../../../../core/theme/nc_theme.dart';
import '../../../../../shared/widgets/design/design.dart';
import '../../../domain/event_model.dart';
import '../../widgets/eventos_ui.dart';
import 'visor_afiche.dart';

/// Cabecera con el afiche (o el ícono del tipo) y acciones de compartir. El afiche se ve entero, sin recortes, sobre
/// una copia desenfocada de sí mismo; al tocarlo se abre a pantalla completa.
class EventoAppBar extends StatelessWidget {
  const EventoAppBar({
    super.key,
    required this.event,
    required this.onCopiar,
    required this.onCompartir,
  });

  final EventModel event;
  final VoidCallback onCopiar;
  final VoidCallback onCompartir;

  void _verAfiche(BuildContext context, String url) => Navigator.of(context).push(MaterialPageRoute<void>(
        fullscreenDialog: true,
        builder: (_) => VisorAfiche(url: url, nombreEvento: event.nombre),
      ));

  @override
  Widget build(BuildContext context) {
    final nc = context.nc;
    final accent = tipoAccent(nc, event.tipo);
    final flyer = (event.flyerUrl?.isNotEmpty ?? false) ? event.flyerUrl : null;
    final respaldo = DecoratedBox(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [accent.tint, nc.tomateA.tint],
        ),
      ),
      child: Center(
          child: Icon(tipoIcon(event.tipo), size: 56, color: accent.ink)),
    );

    return SliverAppBar(
      // Con afiche la cabecera es más alta: un afiche vertical entero se alcanza a leer
      expandedHeight: flyer != null ? 440 : 320,
      pinned: true,
      backgroundColor: nc.bg,
      surfaceTintColor: Colors.transparent,
      shape: const Border(),
      automaticallyImplyLeading: false,
      leadingWidth: 64,
      leading: Padding(
        padding: const EdgeInsets.only(left: 12),
        child: Center(
          child: GlassCircleButton(
            icon: Icons.arrow_back_rounded,
            tooltip: 'Volver',
            onPressed: () => Navigator.of(context).maybePop(),
          ),
        ),
      ),
      actions: [
        if (flyer != null) ...[
          GlassCircleButton(
            icon: Icons.open_in_full_rounded,
            tooltip: 'Ver el afiche completo',
            onPressed: () => _verAfiche(context, flyer),
          ),
          const SizedBox(width: 8),
        ],
        GlassCircleButton(
          icon: Icons.link_rounded,
          tooltip: 'Copiar enlace',
          onPressed: onCopiar,
        ),
        const SizedBox(width: 8),
        GlassCircleButton(
          icon: Icons.ios_share_rounded,
          tooltip: 'Compartir',
          onPressed: onCompartir,
        ),
        const SizedBox(width: 12),
      ],
      flexibleSpace: FlexibleSpaceBar(
        background: Stack(
          fit: StackFit.expand,
          children: [
            if (flyer != null)
              Semantics(
                button: true,
                label: 'Ver el afiche completo',
                excludeSemantics: true,
                child: GestureDetector(
                  onTap: () => _verAfiche(context, flyer),
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      // Fondo: el mismo afiche desenfocado, para llenar los lados sin recortar el afiche
                      ImageFiltered(
                        imageFilter: ImageFilter.blur(sigmaX: 24, sigmaY: 24),
                        child: CachedNetworkImage(
                          imageUrl: flyer,
                          fit: BoxFit.cover,
                          placeholder: (_, __) => respaldo,
                          errorWidget: (_, __, ___) => respaldo,
                        ),
                      ),
                      ColoredBox(color: Colors.black.withValues(alpha: 0.3)),
                      Padding(
                        padding: EdgeInsets.only(top: MediaQuery.paddingOf(context).top + 8, bottom: 34),
                        child: CachedNetworkImage(
                          imageUrl: flyer,
                          fit: BoxFit.contain,
                          placeholder: (_, __) => const SizedBox.shrink(),
                          errorWidget: (_, __, ___) => const SizedBox.shrink(),
                        ),
                      ),
                    ],
                  ),
                ),
              )
            else
              respaldo,
            Positioned(
              left: 0,
              right: 0,
              bottom: -1,
              child: Container(
                height: 30,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: nc.bg,
                  borderRadius:
                      const BorderRadius.vertical(top: Radius.circular(28)),
                ),
                child: const NcSerpentina(width: 44),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
