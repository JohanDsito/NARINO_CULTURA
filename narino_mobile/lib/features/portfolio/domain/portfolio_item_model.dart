/// Elemento de «Fotos y videos», el portafolio multimedia del artista (#70).
class PortfolioItemModel {
  const PortfolioItemModel({
    required this.id,
    required this.esVideo,
    required this.titulo,
    required this.descripcion,
    required this.url,
  });

  final String id;

  /// `VIDEO` en el backend; si no, es una foto (`IMAGEN`).
  final bool esVideo;
  final String titulo;
  final String descripcion;

  /// URL pública del archivo; vacía si no tiene.
  final String url;

  /// Etiqueta del tipo, como en docs/GLOSARIO.md: «Foto» o «Video».
  String get tipo => esVideo ? 'Video' : 'Foto';

  factory PortfolioItemModel.fromJson(Map<String, dynamic> json) =>
      PortfolioItemModel(
        id: json['id']?.toString() ?? '',
        esVideo: json['kind'] == 'VIDEO',
        titulo: json['title']?.toString() ?? '',
        descripcion: json['description']?.toString() ?? '',
        url: json['media_url']?.toString() ?? '',
      );
}
