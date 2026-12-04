import 'dart:convert';
import 'dart:ui' as ui;

import 'package:flutter/widgets.dart';

import 'pilot_signature_painter.dart';

/// Los trazos de la firma del consentimiento, en un lienzo de 600 × 200 (el mismo de la web), y su imagen PNG.
class PilotSignatureController extends ChangeNotifier {
  static const ancho = 600.0;
  static const alto = 200.0;

  final List<List<Offset>> trazos = [];

  /// Un toque sin mover no es una firma.
  bool get vacia => trazos.every((t) => t.length < 2);

  void empezar(Offset punto) {
    trazos.add([punto]);
    notifyListeners();
  }

  void seguir(Offset punto) {
    trazos.last.add(punto);
    notifyListeners();
  }

  void borrar() {
    trazos.clear();
    notifyListeners();
  }

  /// La firma como `data:image/png;base64,…`, o `null` si no hay trazo.
  Future<String?> png() async {
    if (vacia) return null;
    final grabadora = ui.PictureRecorder();
    PilotSignaturePainter(trazos).paint(ui.Canvas(grabadora), const Size(ancho, alto));
    final imagen = await grabadora.endRecording().toImage(ancho.toInt(), alto.toInt());
    final bytes = await imagen.toByteData(format: ui.ImageByteFormat.png);
    imagen.dispose();
    return 'data:image/png;base64,${base64Encode(bytes!.buffer.asUint8List())}';
  }
}
