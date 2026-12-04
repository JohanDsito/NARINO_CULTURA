/// Un bloque de una sección de los Términos (V-0037, G): un subtítulo, un párrafo y viñetas, cada uno opcional.
class BloqueLegal {
  const BloqueLegal({this.subtitulo, this.parrafo, this.vinetas = const []});

  final String? subtitulo;
  final String? parrafo;
  final List<String> vinetas;
}
