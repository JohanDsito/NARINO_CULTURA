import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';

import '../../../../core/theme/nc_theme.dart';
import 'pilot_signature_controller.dart';
import 'pilot_signature_painter.dart';

/// El recuadro para firmar con el dedo, con «Borrar la firma». Los puntos se guardan en el lienzo de 600 × 200, sin
/// importar el ancho de la pantalla.
class PilotSignaturePad extends StatelessWidget {
  const PilotSignaturePad({super.key, required this.controlador, required this.etiqueta, this.error});

  final PilotSignatureController controlador;
  final String etiqueta;
  final String? error;

  @override
  Widget build(BuildContext context) {
    final nc = context.nc;
    final texto = Theme.of(context).textTheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(etiqueta, style: texto.titleSmall),
        const SizedBox(height: 6),
        AspectRatio(
          aspectRatio: PilotSignatureController.ancho / PilotSignatureController.alto,
          child: LayoutBuilder(
            builder: (context, limites) {
              final tam = limites.biggest;
              Offset enLienzo(Offset p) => Offset(
                    p.dx * PilotSignatureController.ancho / tam.width,
                    p.dy * PilotSignatureController.alto / tam.height,
                  );
              return Semantics(
                label: 'Espacio para firmar con el dedo',
                // El recuadro se queda con el dedo desde que toca: si no, firmar hacia arriba o abajo movía la página
                child: RawGestureDetector(
                  gestures: {
                    EagerGestureRecognizer: GestureRecognizerFactoryWithHandlers<EagerGestureRecognizer>(
                      EagerGestureRecognizer.new,
                      (_) {},
                    ),
                  },
                  child: Listener(
                    onPointerDown: (e) => controlador.empezar(enLienzo(e.localPosition)),
                    onPointerMove: (e) => controlador.seguir(enLienzo(e.localPosition)),
                    child: DecoratedBox(
                    // Papel blanco con cualquier tema: así se ve la firma como quedará en el PDF
                    decoration: BoxDecoration(
                      color: Colors.white,
                      border: Border.all(color: nc.border),
                      borderRadius: BorderRadius.circular(12),
                    ),
                      child: CustomPaint(painter: PilotSignaturePainter(controlador.trazos, repaint: controlador), size: tam),
                    ),
                  ),
                ),
              );
            },
          ),
        ),
        Align(
          alignment: Alignment.centerLeft,
          child: TextButton(onPressed: controlador.borrar, child: const Text('Borrar la firma')),
        ),
        if (error != null) Text(error!, style: texto.bodySmall?.copyWith(color: nc.error)),
      ],
    );
  }
}
