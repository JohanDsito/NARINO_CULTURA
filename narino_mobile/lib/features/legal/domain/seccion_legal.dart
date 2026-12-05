import 'bloque_legal.dart';

/// Una sección numerada de los Términos (V-0037, G).
class SeccionLegal {
  const SeccionLegal({required this.id, required this.titulo, required this.bloques});

  final String id;
  final String titulo;
  final List<BloqueLegal> bloques;
}
