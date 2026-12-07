import '../../../core/utils/json_num.dart';

export 'music_genre_model.dart';
export 'musical_work_model.dart';
export 'musician_review_model.dart';

class MusicianModel {
  final String slug;
  final String name;
  final String? bio;
  final String? city;
  final String? photoUrl;
  final String? coverUrl;
  final List<String> genres;
  final String? aggregationType;
  final bool isFollowing;
  final int followersCount;
  final double averageRating;
  final int reviewsCount;
  final bool isVerified;

  /// Las plataformas de música del perfil (#512), con el nombre de campo del backend ([camposDeContacto]); vacías si
  /// no hay. El teléfono y los demás enlaces son de la cuenta (V-0035).
  final Map<String, String> enlacesYContacto;

  /// Lo que la persona publicó de su cuenta (V-0035), de `contact`: el teléfono y los enlaces, con la red como clave
  /// (`website`, `instagram`, …). Vacíos si no publicó nada.
  final String telefonoPublico;
  final Map<String, String> redesPublicas;

  /// Slug de su perfil de artista, si también publica obras de arte; null si no. Su perfil muestra entonces esas obras
  /// junto a las musicales.
  final String? artistProfileSlug;

  /// Red → campo de `contact`.
  static const _redes = {
    'website': 'website_url',
    'instagram': 'instagram_url',
    'facebook': 'facebook_url',
    'tiktok': 'tiktok_url',
    'youtube': 'youtube_url',
  };

  /// Las plataformas de música que edita el músico, las mismas que la web.
  static const camposDeContacto = [
    'spotify_url',
    'soundcloud_url',
    'apple_music_url',
  ];

  const MusicianModel({
    required this.slug,
    required this.name,
    this.bio,
    this.city,
    this.photoUrl,
    this.coverUrl,
    required this.genres,
    this.aggregationType,
    required this.isFollowing,
    required this.followersCount,
    required this.averageRating,
    required this.reviewsCount,
    required this.isVerified,
    this.enlacesYContacto = const {},
    this.telefonoPublico = '',
    this.redesPublicas = const {},
    this.artistProfileSlug,
  });

  factory MusicianModel.fromJson(Map<String, dynamic> json) {
    final contacto = json['contact'] is Map ? (json['contact'] as Map) : const {};
    final rawGenres = json['genres'] ?? json['generos'] ?? const [];
    final genres = <String>[];
    if (rawGenres is List) {
      for (final g in rawGenres) {
        if (g is Map) {
          final n = g['name']?.toString() ?? g['nombre']?.toString() ?? '';
          if (n.isNotEmpty) genres.add(n);
        } else if (g is String && g.isNotEmpty) {
          genres.add(g);
        }
      }
    }

    return MusicianModel(
      slug: json['slug']?.toString() ?? '',
      name: json['artistic_name']?.toString() ?? json['name']?.toString() ?? '',
      bio: json['bio']?.toString() ?? json['biography']?.toString(),
      city: json['city']?.toString() ?? json['ciudad']?.toString(),
      // `avatar_url` viene en la versión compacta (p. ej. el músico de un tema recomendado)
      photoUrl: json['profile_image_url']?.toString().isNotEmpty == true
          ? json['profile_image_url']?.toString()
          : json['avatar_url']?.toString().isNotEmpty == true
              ? json['avatar_url']?.toString()
              : null,
      coverUrl: json['cover_url']?.toString() ??
          json['coverUrl']?.toString() ??
          json['banner_url']?.toString(),
      genres: genres,
      aggregationType: json['aggregation_type']?.toString() ??
          json['tipo_agrupacion']?.toString(),
      isFollowing: json['is_following'] as bool? ??
          json['isFollowing'] as bool? ??
          false,
      followersCount:
          parseJsonInt(json['followers_count'] ?? json['followersCount']),
      averageRating:
          double.tryParse(json['average_rating']?.toString() ?? '') ??
              double.tryParse(json['rating']?.toString() ?? '') ??
              0.0,
      reviewsCount: parseJsonInt(json['reviews_count'] ?? json['reviewsCount']),
      isVerified:
          json['is_verified'] as bool? ?? json['isVerified'] as bool? ?? false,
      enlacesYContacto: {
        for (final c in camposDeContacto) c: json[c]?.toString() ?? '',
      },
      telefonoPublico: contacto['phone']?.toString().trim() ?? '',
      redesPublicas: {
        for (final r in _redes.entries)
          if ((contacto[r.value]?.toString().trim() ?? '').isNotEmpty) r.key: contacto[r.value].toString().trim(),
      },
      artistProfileSlug: (json['artist_profile_slug']?.toString() ?? '').isEmpty
          ? null
          : json['artist_profile_slug'].toString(),
    );
  }

  MusicianModel copyWith({bool? isFollowing, int? followersCount}) =>
      MusicianModel(
        slug: slug,
        name: name,
        bio: bio,
        city: city,
        photoUrl: photoUrl,
        coverUrl: coverUrl,
        genres: genres,
        aggregationType: aggregationType,
        isFollowing: isFollowing ?? this.isFollowing,
        followersCount: followersCount ?? this.followersCount,
        averageRating: averageRating,
        reviewsCount: reviewsCount,
        isVerified: isVerified,
        // Antes se perdían al seguir o dejar de seguir
        enlacesYContacto: enlacesYContacto,
        telefonoPublico: telefonoPublico,
        redesPublicas: redesPublicas,
        artistProfileSlug: artistProfileSlug,
      );
}
