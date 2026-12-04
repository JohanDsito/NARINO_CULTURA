import 'package:flutter/material.dart';

/// La foto de perfil a pantalla completa (V-0034): fondo oscuro, zoom con dos dedos o doble toque, y se cierra
/// deslizando hacia abajo o con la X. Muestra la imagen completa, no la miniatura del círculo.
class NcVisorFoto extends StatefulWidget {
  const NcVisorFoto({super.key, required this.imagen, required this.nombre});

  final ImageProvider imagen;
  final String nombre;

  /// Distancia que hay que deslizar hacia abajo para cerrar.
  static const umbralCierre = 120.0;

  static Future<void> abrir(BuildContext context, {required ImageProvider imagen, required String nombre}) {
    return Navigator.of(context, rootNavigator: true).push(PageRouteBuilder<void>(
      opaque: false,
      barrierColor: Colors.black,
      pageBuilder: (_, __, ___) => NcVisorFoto(imagen: imagen, nombre: nombre),
      transitionsBuilder: (_, animacion, __, hijo) => FadeTransition(opacity: animacion, child: hijo),
    ));
  }

  @override
  State<NcVisorFoto> createState() => _NcVisorFotoState();
}

class _NcVisorFotoState extends State<NcVisorFoto> {
  final _zoom = TransformationController();
  double _arrastre = 0;

  @override
  void dispose() {
    _zoom.dispose();
    super.dispose();
  }

  bool get _ampliada => _zoom.value.getMaxScaleOnAxis() > 1.01;

  void _dobleToque(TapDownDetails toque) {
    if (_ampliada) {
      _zoom.value = Matrix4.identity();
    } else {
      // Amplía 2,5 veces alrededor del punto tocado
      const escala = 2.5;
      final p = toque.localPosition;
      _zoom.value = Matrix4.identity()
        ..translateByDouble(-p.dx * (escala - 1), -p.dy * (escala - 1), 0, 1)
        ..scaleByDouble(escala, escala, 1, 1);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      body: Stack(
        children: [
          // Deslizar hacia abajo cierra, solo si la foto no está ampliada (si lo está, se mueve dentro de ella)
          GestureDetector(
            onVerticalDragUpdate: _ampliada ? null : (d) => setState(() => _arrastre = (_arrastre + d.delta.dy).clamp(0, 400)),
            onVerticalDragEnd: _ampliada
                ? null
                : (_) {
                    if (_arrastre > NcVisorFoto.umbralCierre) {
                      Navigator.of(context).pop();
                    } else {
                      setState(() => _arrastre = 0);
                    }
                  },
            onDoubleTapDown: _dobleToque,
            onDoubleTap: () => setState(() {}),
            child: Transform.translate(
              offset: Offset(0, _arrastre),
              child: InteractiveViewer(
                transformationController: _zoom,
                minScale: 1,
                maxScale: 4,
                onInteractionEnd: (_) => setState(() {}),
                child: Center(
                  child: Image(
                    image: widget.imagen,
                    fit: BoxFit.contain,
                    semanticLabel: 'Foto de perfil de ${widget.nombre}',
                  ),
                ),
              ),
            ),
          ),
          SafeArea(
            child: Align(
              alignment: Alignment.topRight,
              child: IconButton(
                tooltip: 'Cerrar',
                iconSize: 28,
                color: Colors.white,
                icon: const Icon(Icons.close_rounded),
                onPressed: () => Navigator.of(context).pop(),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
