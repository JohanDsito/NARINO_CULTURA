import 'category_model.dart';

export 'catalogo_narino.dart';
export 'category_model.dart';

/// Modelo de dominio que representa una obra de arte dentro del catálogo/marketplace.
class ArtworkModel {
  final String id;
  final String titulo;
  final String descripcion;

  /// Nombre de la categoría para mostrar (de `category_detail.name`).
  final String categoria;

  /// Id de la categoría en el backend (`category`), para editar/filtrar.
  final int? categoriaId;
  final String? tecnica;
  final String? dimensiones;
  final int? anio;
  final double? precio;
  final String estado;
  final List<String> imagenes;
  final String artistaId;
  final String artistaSlug;
  final String artistaNombre;
  final String? artistaFoto;
  final int viewsCount;
  final bool esFavorito;
  final DateTime creadoEn;

  /// Descripción sugerida por la IA (`ai_description`): un borrador que solo
  /// recibe el artista de la obra; vacía para los demás o si no hay.
  final String aiDescription;

  /// Etiquetas sugeridas por la IA (`ai_tags`).
  final List<String> aiTags;

  /// Obra de prueba del piloto (`is_pilot_test`, V-0036): solo se compra dentro de una sesión del piloto.
  final bool esDePrueba;

  /// Medidas para el envío (V-0037): centímetros y kilos; `null` si el artista no las escribió.
  final double? altoCm;
  final double? anchoCm;
  final double? fondoCm;
  final double? pesoKg;

  /// Se quiebra (vidrio, cerámica): pide un empaque con cuidado.
  final bool esFragil;

  const ArtworkModel({
    required this.id,
    required this.titulo,
    required this.descripcion,
    required this.categoria,
    this.categoriaId,
    this.tecnica,
    this.dimensiones,
    this.anio,
    this.precio,
    required this.estado,
    required this.imagenes,
    required this.artistaId,
    this.artistaSlug = '',
    required this.artistaNombre,
    this.artistaFoto,
    required this.viewsCount,
    required this.esFavorito,
    required this.creadoEn,
    this.aiDescription = '',
    this.aiTags = const [],
    this.esDePrueba = false,
    this.altoCm,
    this.anchoCm,
    this.fondoCm,
    this.pesoKg,
    this.esFragil = false,
  });

  factory ArtworkModel.fromJson(Map<String, dynamic> json) {
    // Backend returns English field names; Spanish names kept as fallback for
    // any legacy or locally-constructed JSON.

    // ── image URLs ──────────────────────────────────────────────────────────
    // Primary: extract image_url from the nested `images` list.
    final List<String> imagenes = [];
    final rawImages = json['images'];
    if (rawImages is List) {
      for (final item in rawImages) {
        if (item is Map<String, dynamic>) {
          final url = item['image_url'] as String? ?? '';
          if (url.isNotEmpty) imagenes.add(url);
        }
      }
    }
    // Fallback: flat `imagenes` list (Spanish field name).
    if (imagenes.isEmpty) {
      final rawImagenes = json['imagenes'];
      if (rawImagenes is List) {
        imagenes.addAll(
          rawImagenes.map((e) => e.toString()).where((s) => s.isNotEmpty),
        );
      }
    }
    // Prepend main_image_url when it isn't already the first entry.
    final mainUrl = json['main_image_url'] as String? ?? '';
    if (mainUrl.isNotEmpty) {
      imagenes.remove(mainUrl);
      imagenes.insert(0, mainUrl);
    }

    // ── artist name ─────────────────────────────────────────────────────────
    // El nombre artístico viene en artist_name; el slug es solo el último recurso.
    String artistaNombre = json['artist_name'] as String? ??
        json['artista_nombre'] as String? ??
        '';
    if (artistaNombre.isEmpty) {
      final slug = json['artist_slug'] as String? ?? '';
      if (slug.isNotEmpty) {
        artistaNombre = slug
            .split('-')
            .map(
                (w) => w.isEmpty ? w : '${w[0].toUpperCase()}${w.substring(1)}')
            .join(' ');
      }
    }

    // ── price ────────────────────────────────────────────────────────────────
    final priceRaw = json['price'] ?? json['precio'];
    final precioNum =
        priceRaw != null ? double.tryParse(priceRaw.toString()) : null;
    // El backend usa price = 0 para obras solo de exhibición.
    final precio = (precioNum == null || precioNum <= 0) ? null : precioNum;

    // ── status (normalise English → Spanish internal values) ─────────────────
    // Solo subasta y vendida son estados explícitos; cualquier otro valor
    // (available, for_sale, active, published, vacío, desconocido) → disponible.
    final rawStatus =
        (json['status'] as String? ?? json['estado'] as String? ?? '')
            .toLowerCase();
    final String estado;
    switch (rawStatus) {
      case 'in_auction':
      case 'en_subasta':
        estado = 'en_subasta';
      case 'sold':
      case 'vendida':
      case 'vendido':
        estado = 'vendida';
      case 'inactiva':
      case 'inactive':
      case 'inactivo':
        estado = 'inactiva';
      default:
        estado = 'disponible';
    }

    // ── category ─────────────────────────────────────────────────────────────
    // `category` es el id; el nombre viene en `category_detail`.
    final categoriaRaw = json['category'];
    final detalle = json['category_detail'];
    final categoriaId = categoriaRaw is int
        ? categoriaRaw
        : int.tryParse(categoriaRaw?.toString() ?? '');
    final nombreDetalle =
        detalle is Map ? detalle['name']?.toString() ?? '' : '';
    String categoria = json['categoria'] as String? ?? nombreDetalle;
    if (categoria.isEmpty && categoriaRaw is String && categoriaId == null) {
      categoria = categoriaRaw; // datos locales/antiguos con el nombre
    }
    categoria = CategoryModel(id: 0, name: categoria, slug: '').displayName;

    // ── optional text fields ─────────────────────────────────────────────────
    final tecnicaRaw =
        json['technique'] as String? ?? json['tecnica'] as String?;
    final dimensionesRaw =
        json['dimensions'] as String? ?? json['dimensiones'] as String?;

    final aiTags = tagsDesde(json['ai_tags']);

    return ArtworkModel(
      id: json['id']?.toString() ?? '',
      titulo: json['title'] as String? ?? json['titulo'] as String? ?? '',
      descripcion: json['description'] as String? ??
          json['descripcion'] as String? ??
          '',
      categoria: categoria,
      categoriaId: categoriaId,
      tecnica: (tecnicaRaw?.isEmpty ?? true) ? null : tecnicaRaw,
      dimensiones: (dimensionesRaw?.isEmpty ?? true) ? null : dimensionesRaw,
      anio: json['anio'] as int?,
      precio: precio,
      estado: estado,
      imagenes: imagenes,
      artistaId:
          json['artist']?.toString() ?? json['artista_id']?.toString() ?? '',
      artistaSlug: json['artist_slug'] as String? ?? '',
      artistaNombre: artistaNombre,
      artistaFoto: json['artista_foto'] as String?,
      viewsCount: json['views_count'] as int? ?? 0,
      esFavorito: json['es_favorito'] as bool? ?? false,
      creadoEn: DateTime.tryParse(json['created_at'] as String? ??
              json['creado_en'] as String? ??
              '') ??
          DateTime.now(),
      aiDescription: json['ai_description'] as String? ?? '',
      aiTags: aiTags,
      esDePrueba: json['is_pilot_test'] == true,
      altoCm: _decimal(json['height_cm']),
      anchoCm: _decimal(json['width_cm']),
      fondoCm: _decimal(json['depth_cm']),
      pesoKg: _decimal(json['weight_kg']),
      esFragil: json['is_fragile'] == true,
    );
  }

  /// Los `DecimalField` llegan como texto («60.0»).
  static double? _decimal(Object? valor) => double.tryParse(valor?.toString() ?? '');

  /// Etiquetas de la IA (`ai_tags`): solo textos no vacíos.
  static List<String> tagsDesde(Object? raw) => raw is List
      ? raw.map((e) => e.toString()).where((t) => t.isNotEmpty).toList()
      : <String>[];

  ArtworkModel copyWith({
    bool? esFavorito,
    String? aiDescription,
    List<String>? aiTags,
  }) =>
      ArtworkModel(
        id: id,
        titulo: titulo,
        descripcion: descripcion,
        categoria: categoria,
        categoriaId: categoriaId,
        tecnica: tecnica,
        dimensiones: dimensiones,
        anio: anio,
        precio: precio,
        estado: estado,
        imagenes: imagenes,
        artistaId: artistaId,
        artistaSlug: artistaSlug,
        artistaNombre: artistaNombre,
        artistaFoto: artistaFoto,
        viewsCount: viewsCount,
        esFavorito: esFavorito ?? this.esFavorito,
        creadoEn: creadoEn,
        aiDescription: aiDescription ?? this.aiDescription,
        aiTags: aiTags ?? this.aiTags,
        esDePrueba: esDePrueba,
        altoCm: altoCm,
        anchoCm: anchoCm,
        fondoCm: fondoCm,
        pesoKg: pesoKg,
        esFragil: esFragil,
      );

  /// Hay una descripción sugerida por revisar (#S2): existe y no es ya la
  /// descripción de la obra. La sugerida nunca reemplaza sola la del artista.
  bool get tieneSugerencia {
    final sugerida = aiDescription.trim();
    return sugerida.isNotEmpty && sugerida != descripcion.trim();
  }

  bool get isDisponible => estado == 'disponible';
}
