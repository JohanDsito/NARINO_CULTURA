/// Colaborador de un taller o agrupación (RF41): su nombre, su oficio y, si tiene perfil público, su enlace.
class ColaboradorTaller {
  const ColaboradorTaller({
    required this.nombre,
    required this.oficio,
    this.artistaSlug,
    this.artistaNombre,
  });

  final String nombre;
  final String oficio;

  /// Slug del perfil del colaborador; `null` si no tiene.
  final String? artistaSlug;
  final String? artistaNombre;

  /// `{ "name", "trade", "artist": {"slug", "artistic_name"} | null }`.
  factory ColaboradorTaller.fromJson(Map<String, dynamic> json) {
    final artista = json['artist'];
    final slug = artista is Map ? artista['slug']?.toString() : null;
    return ColaboradorTaller(
      nombre: json['name']?.toString() ?? '',
      oficio: json['trade']?.toString() ?? '',
      artistaSlug: (slug == null || slug.isEmpty) ? null : slug,
      artistaNombre: artista is Map ? artista['artistic_name']?.toString() : null,
    );
  }
}

/// El slug que se escribió en «Enlace de su perfil (opcional)»: se acepta el slug solo o el enlace completo al
/// perfil (se toma su último tramo). Vacío si no se escribió nada.
String slugDeEnlace(String texto) {
  final partes = texto.trim().split('/').where((p) => p.trim().isNotEmpty);
  return partes.isEmpty ? '' : partes.last.trim();
}
