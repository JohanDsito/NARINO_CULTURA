import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';

/// El afiche del evento a pantalla completa: se ve entero y se amplía con dos dedos para leer la letra pequeña.
class VisorAfiche extends StatelessWidget {
  const VisorAfiche({super.key, required this.url, required this.nombreEvento});

  final String url;
  final String nombreEvento;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(
        backgroundColor: Colors.black,
        foregroundColor: Colors.white,
        surfaceTintColor: Colors.transparent,
        leading: IconButton(
          icon: const Icon(Icons.close_rounded),
          tooltip: 'Cerrar',
          onPressed: () => Navigator.of(context).pop(),
        ),
        title: Text(nombreEvento, maxLines: 1, overflow: TextOverflow.ellipsis),
      ),
      body: InteractiveViewer(
        maxScale: 5,
        child: Center(
          child: CachedNetworkImage(
            imageUrl: url,
            fit: BoxFit.contain,
            imageBuilder: (_, imagen) => Semantics(
              image: true,
              label: 'Afiche de $nombreEvento',
              child: Image(image: imagen, fit: BoxFit.contain),
            ),
            placeholder: (_, __) => const CircularProgressIndicator(color: Colors.white),
            errorWidget: (_, __, ___) => const Padding(
              padding: EdgeInsets.all(24),
              child: Text('No pudimos cargar el afiche.',
                  textAlign: TextAlign.center, style: TextStyle(color: Colors.white)),
            ),
          ),
        ),
      ),
    );
  }
}
