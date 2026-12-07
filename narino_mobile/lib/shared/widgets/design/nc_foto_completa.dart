import 'dart:ui' show ImageFilter;

import 'package:flutter/material.dart';

/// Una foto que se ve completa en un recuadro de cualquier proporción: va entera ([BoxFit.contain]) sobre una copia
/// suya ampliada y desenfocada que llena lo que sobra. Así un afiche vertical o una obra alta no pierden la parte de
/// arriba ni la de abajo, y el recuadro no queda con franjas vacías (7-dic, como en la web).
class NcFotoCompleta extends StatelessWidget {
  const NcFotoCompleta({super.key, required this.imagen, this.margen = EdgeInsets.zero});

  final ImageProvider imagen;

  /// Espacio alrededor de la foto completa (por ejemplo, para dejar libre el pie con el título).
  final EdgeInsetsGeometry margen;

  @override
  Widget build(BuildContext context) {
    return Stack(
      fit: StackFit.expand,
      children: [
        ImageFiltered(
          imageFilter: ImageFilter.blur(sigmaX: 24, sigmaY: 24, tileMode: TileMode.mirror),
          child: DecoratedBox(
            decoration: BoxDecoration(image: DecorationImage(image: imagen, fit: BoxFit.cover)),
          ),
        ),
        const ColoredBox(color: Color(0x33000000)),
        Padding(
          padding: margen,
          child: DecoratedBox(
            decoration: BoxDecoration(image: DecorationImage(image: imagen, fit: BoxFit.contain)),
          ),
        ),
      ],
    );
  }
}
