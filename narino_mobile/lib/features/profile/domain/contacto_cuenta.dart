/// Contacto y redes de la cuenta (#512), como los manda `users/me`. Solo el gestor cultural y el artista los tienen y
/// los publican (con [publico] encendido); el comprador y el administrador solo tienen el teléfono (#518).
class ContactoCuenta {
  const ContactoCuenta({
    this.apellido = '',
    this.correo = '',
    this.telefono = '',
    this.enlaces = const {},
    this.publico = false,
  });

  /// Red → campo del backend.
  static const campos = {
    'website': 'website_url',
    'instagram': 'instagram_url',
    'facebook': 'facebook_url',
    'tiktok': 'tiktok_url',
    'youtube': 'youtube_url',
  };

  final String apellido;

  /// El correo de la cuenta: privado, solo lo ve la persona en «Mi perfil» (V-0035).
  final String correo;
  final String telefono;

  /// Red (`website`, `instagram`, …) → enlace; vacío si no hay.
  final Map<String, String> enlaces;

  /// «Mostrar mi contacto y mis enlaces en público».
  final bool publico;

  factory ContactoCuenta.fromJson(Map<String, dynamic> json) => ContactoCuenta(
        apellido: json['last_name']?.toString() ?? '',
        correo: json['email']?.toString() ?? '',
        telefono: json['phone']?.toString() ?? '',
        enlaces: {for (final c in campos.entries) c.key: json[c.value]?.toString() ?? ''},
        publico: json['show_public_contact'] == true,
      );
}

/// `true` si el rol (normalizado: `artista`, `gestor`, …) organiza eventos y puede publicar su contacto.
bool publicaSuContacto(String? rol) => rol == 'artista' || rol == 'gestor';
