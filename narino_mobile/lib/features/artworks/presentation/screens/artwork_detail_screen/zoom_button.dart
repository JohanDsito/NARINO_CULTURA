import 'package:flutter/material.dart';

import '../../../../../core/theme/app_typography.dart';

class ZoomButton extends StatelessWidget {
  const ZoomButton({super.key, required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    // TalkBack anuncia qué hace: el texto visible «Ver» solo no lo dice (MO-ACC-02)
    return Semantics(
      container: true,
      button: true,
      label: 'Ver la imagen en pantalla completa',
      onTap: onTap,
      excludeSemantics: true,
      // RNF09: el área que se toca mide al menos 48 × 48 (el borde alrededor del chip también responde); el chip se
      // ve igual, centrado en ella
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
          child: Align(widthFactor: 1, heightFactor: 1, child: _boton()),
        ),
      ),
    );
  }

  Widget _boton() {
    return Material(
      color: Colors.black54,
      borderRadius: BorderRadius.circular(99),
      child: InkWell(
        borderRadius: BorderRadius.circular(99),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.zoom_out_map, size: 15, color: Colors.white),
              const SizedBox(width: 5),
              Text('Ver', style: AppTypography.caption(color: Colors.white)),
            ],
          ),
        ),
      ),
    );
  }
}
