/// Una pantalla de la plataforma (V-0036), con la misma ruta en la web y en la app: la obra que compra la T5.
class PilotTaskPage {
  const PilotTaskPage({required this.etiqueta, required this.ruta});

  final String etiqueta;
  final String ruta;

  /// Una ruta de la app: empieza por `/` y no por `//`, que sería otro sitio.
  bool get esInterna => ruta.startsWith('/') && !ruta.startsWith('//');

  factory PilotTaskPage.fromJson(Map<String, dynamic> json) =>
      PilotTaskPage(etiqueta: (json['label'] ?? '').toString(), ruta: (json['path'] ?? '').toString());
}
