import 'package:flutter/material.dart';

import '../../../../../core/constants/limites.dart';
import '../../../../../core/utils/glosario.dart';
import 'edit_profile_section.dart';
import 'enlaces.dart';

/// Un campo por red, acepta enlace o `@usuario`: "Tus redes" del perfil artístico o, con [extra], «Contacto y redes»
/// de la cuenta (#512).
class EditProfileLinksSection extends StatelessWidget {
  const EditProfileLinksSection({
    super.key,
    required this.links,
    this.titulo = 'Tus redes',
    this.antes = const [],
    this.extra = const [],
  });

  /// Red (`website`, `instagram`, `facebook`, `tiktok`, `youtube`) → su campo.
  final Map<String, TextEditingController> links;
  final String titulo;

  /// Campos antes de las redes y después de ellas.
  final List<Widget> antes;
  final List<Widget> extra;

  @override
  Widget build(BuildContext context) {
    final redes = links.keys.toList();
    return EditProfileSection(
      titulo: titulo,
      subtitulo: TextosPerfil.ayudaRedes,
      children: [
        ...antes,
        for (final red in redes) ...[
          TextFormField(
            controller: links[red],
            keyboardType: TextInputType.url,
            autocorrect: false,
            maxLength: Limites.enlace,
            decoration: InputDecoration(
              labelText: _nombre(red),
              hintText: _ejemplo(red),
              prefixIcon: Icon(_icono(red)),
              counterText: '',
            ),
            validator: (v) => enlaceValido(normalizarEnlace(red, v ?? ''))
                ? null
                : TextosPerfil.revisaElEnlace,
          ),
          if (red != redes.last) const SizedBox(height: 12),
        ],
        ...extra,
      ],
    );
  }

  static String _nombre(String red) => switch (red) {
        'website' => TextosPerfil.sitioWeb,
        'instagram' => 'Instagram',
        'facebook' => 'Facebook',
        'youtube' => 'YouTube',
        _ => 'TikTok',
      };

  static String _ejemplo(String red) => switch (red) {
        'website' => 'tusitio.com',
        'facebook' => 'facebook.com/tu.pagina',
        'youtube' => '@tucanal',
        _ => '@tuusuario',
      };

  static IconData _icono(String red) => switch (red) {
        'website' => Icons.language_rounded,
        'instagram' => Icons.camera_alt_outlined,
        'facebook' => Icons.facebook_rounded,
        'youtube' => Icons.smart_display_outlined,
        _ => Icons.music_video_outlined,
      };
}
