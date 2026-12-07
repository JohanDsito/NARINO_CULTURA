import 'musical_work_model.dart';

/// Obra del catálogo público de música (`GET musicians/works/catalog/`): la obra y quién la hizo.
class ObraMusicalCatalogo {
  const ObraMusicalCatalogo({
    required this.obra,
    required this.musicianName,
    required this.musicianSlug,
    this.musicianImageUrl,
  });

  final MusicalWorkModel obra;
  final String musicianName;

  /// Para abrir el perfil del músico (`/musicians/{slug}`).
  final String musicianSlug;

  /// Foto del músico, o `null` si no tiene.
  final String? musicianImageUrl;

  factory ObraMusicalCatalogo.fromJson(Map<String, dynamic> json) {
    final foto = json['musician_image_url']?.toString().trim() ?? '';
    return ObraMusicalCatalogo(
      obra: MusicalWorkModel.fromJson(json),
      musicianName: json['musician_name']?.toString() ?? '',
      musicianSlug: json['musician_slug']?.toString() ?? '',
      musicianImageUrl: foto.isEmpty ? null : foto,
    );
  }
}
