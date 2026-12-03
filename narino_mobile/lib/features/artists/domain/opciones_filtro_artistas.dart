/// Los valores que hay para filtrar el directorio de artistas (V-0034), de `artists/filter-options/`.
class OpcionesFiltroArtistas {
  const OpcionesFiltroArtistas({
    this.disciplinas = const [],
    this.ciudades = const [],
    this.oficios = const [],
  });

  factory OpcionesFiltroArtistas.fromJson(Map<String, dynamic> json) =>
      OpcionesFiltroArtistas(
        disciplinas: _textos(json['disciplines']),
        ciudades: _textos(json['cities']),
        oficios: _textos(json['services']),
      );

  final List<String> disciplinas;
  final List<String> ciudades;
  final List<String> oficios;

  static List<String> _textos(Object? valor) =>
      valor is List ? valor.whereType<String>().toList() : const [];
}
