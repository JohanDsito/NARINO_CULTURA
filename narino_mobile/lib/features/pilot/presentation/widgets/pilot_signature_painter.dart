import 'dart:ui' as ui;

import 'package:flutter/widgets.dart';

import 'pilot_signature_controller.dart';

/// Dibuja los trazos de la firma, guardados en el lienzo de 600 × 200, al tamaño que tenga en la pantalla.
class PilotSignaturePainter extends CustomPainter {
  PilotSignaturePainter(this.trazos, {super.repaint});

  final List<List<Offset>> trazos;

  /// Tinta oscura sobre el papel blanco del recuadro, con cualquier tema: es la imagen que va al PDF.
  static const tinta = Color(0xFF1F2937);

  @override
  void paint(Canvas canvas, Size size) {
    canvas.scale(size.width / PilotSignatureController.ancho, size.height / PilotSignatureController.alto);
    final pincel = Paint()
      ..color = tinta
      ..strokeWidth = 2.5
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..style = PaintingStyle.stroke;
    for (final trazo in trazos) {
      canvas.drawPoints(ui.PointMode.polygon, trazo, pincel);
    }
  }

  @override
  bool shouldRepaint(PilotSignaturePainter oldDelegate) => true;
}
