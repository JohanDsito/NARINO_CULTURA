import 'package:narino_cultura/features/artworks/domain/artwork_model.dart';

ArtworkModel aucArtwork({
  String id = 'o1',
  String titulo = 'Cóndor',
  String estado = 'disponible',
  double? precio = 320000,
  DateTime? creadoEn,
  List<String> imagenes = const [],
}) =>
    ArtworkModel(
      id: id,
      titulo: titulo,
      descripcion: '',
      categoria: 'Pintura',
      precio: precio,
      estado: estado,
      imagenes: imagenes,
      artistaId: 'artista-1',
      artistaNombre: 'María Torres',
      viewsCount: 0,
      esFavorito: false,
      creadoEn: creadoEn ?? DateTime(2026, 1, 1),
    );
