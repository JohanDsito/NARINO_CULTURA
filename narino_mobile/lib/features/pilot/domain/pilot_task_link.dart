/// Material de ejemplo para descargar (V-0036): imágenes de obra (T3) y un afiche (T7).
class PilotTaskLink {
  const PilotTaskLink({required this.etiqueta, required this.url});

  final String etiqueta;
  final String url;

  /// Solo se abren direcciones http(s), aunque las arme el backend.
  Uri? get uri {
    final u = Uri.tryParse(url);
    return u != null && (u.scheme == 'http' || u.scheme == 'https') && u.host.isNotEmpty ? u : null;
  }

  factory PilotTaskLink.fromJson(Map<String, dynamic> json) =>
      PilotTaskLink(etiqueta: (json['label'] ?? '').toString(), url: (json['url'] ?? '').toString());
}
