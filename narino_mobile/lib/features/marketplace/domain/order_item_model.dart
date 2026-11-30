import '../../../core/utils/json_num.dart';
class OrderItemModel {
  const OrderItemModel({
    required this.obraId,
    required this.obraTitulo,
    required this.artistaNombre,
    required this.precio,
    this.imagenUrl,
  });

  /// Id de la obra; nulo si la obra fue eliminada (la orden conserva título y artista).
  final String? obraId;
  final String obraTitulo;
  final String artistaNombre;
  final double precio;
  final String? imagenUrl;

  String get precioFormateado {
    final n = precio
        .toStringAsFixed(0)
        .replaceAllMapped(RegExp(r'(\d)(?=(\d{3})+$)'), (m) => '${m[1]}.');
    return '\$$n COP';
  }

  factory OrderItemModel.fromJson(Map<String, dynamic> json) => OrderItemModel(
        obraId: textoNoVacio(json['artwork']) ?? textoNoVacio(json['obra_id']),
        obraTitulo: json['artwork_title']?.toString() ??
            json['obra_titulo']?.toString() ??
            '',
        artistaNombre: json['artist_name']?.toString() ??
            json['artista_nombre']?.toString() ??
            '',
        precio: double.tryParse(
              (json['price'] ?? json['precio'] ?? 0).toString(),
            ) ??
            0,
        imagenUrl: textoNoVacio(json['artwork_image_url']) ??
            textoNoVacio(json['imagen_url']),
      );
}
