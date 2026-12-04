/// Una dirección de «Mis direcciones» (V-0037): quién recibe y su teléfono, el municipio del DANE, la dirección, el
/// barrio y las indicaciones. Siempre hay una principal.
class DireccionModel {
  const DireccionModel({
    this.id = '',
    required this.destinatario,
    required this.telefono,
    required this.municipio,
    this.municipioNombre = '',
    this.departamentoNombre = '',
    required this.direccion,
    this.barrio = '',
    this.indicaciones = '',
    this.principal = false,
  });

  final String id;
  final String destinatario;
  final String telefono;

  /// Código DIVIPOLA del municipio.
  final String municipio;
  final String municipioNombre;
  final String departamentoNombre;
  final String direccion;
  final String barrio;
  final String indicaciones;
  final bool principal;

  factory DireccionModel.fromJson(Map<String, dynamic> json) {
    // `place` es null si el municipio salió de la DIVIPOLA: la dirección se sigue mostrando con su código
    final lugar = json['place'] is Map ? (json['place'] as Map).cast<String, dynamic>() : const <String, dynamic>{};
    return DireccionModel(
      id: '${json['id'] ?? ''}',
      destinatario: '${json['recipient_name'] ?? ''}',
      telefono: '${json['recipient_phone'] ?? ''}',
      municipio: '${json['municipality'] ?? ''}',
      municipioNombre: '${lugar['name'] ?? ''}',
      departamentoNombre: '${lugar['department_name'] ?? ''}',
      direccion: '${json['address_line'] ?? ''}',
      barrio: '${json['neighborhood'] ?? ''}',
      indicaciones: '${json['instructions'] ?? ''}',
      principal: json['is_default'] == true,
    );
  }

  Map<String, dynamic> toJson() => {
        'recipient_name': destinatario,
        'recipient_phone': telefono,
        'municipality': municipio,
        'address_line': direccion,
        'neighborhood': barrio,
        'instructions': indicaciones,
        'is_default': principal,
      };

  /// «Pasto, Nariño»; sin el lugar, el código del municipio.
  String get lugar => municipioNombre.isEmpty ? municipio : '$municipioNombre, $departamentoNombre';

  /// «Calle 18 # 25-30, Centro · Pasto, Nariño».
  String get resumen => '$direccion${barrio.isEmpty ? '' : ', $barrio'} · $lugar';
}
