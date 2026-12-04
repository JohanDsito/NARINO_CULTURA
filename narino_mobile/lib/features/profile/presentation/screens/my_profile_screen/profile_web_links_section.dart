import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../../../core/theme/nc_theme.dart';
import 'profile_option_group.dart';
import 'profile_option_tile.dart';
import 'profile_section_title.dart';

/// "Mi contacto": el correo, el teléfono y los enlaces de la cuenta, que la persona siempre ve aquí aunque no los haya
/// publicado (V-0035). Los enlaces abren en el navegador.
class ProfileWebLinksSection extends StatelessWidget {
  const ProfileWebLinksSection({
    super.key,
    required this.links,
    this.correo = '',
    this.telefono = '',
  });

  /// Pares red → URL, solo los que tienen valor.
  final List<MapEntry<String, String>> links;
  final String correo;
  final String telefono;

  @override
  Widget build(BuildContext context) {
    final nc = context.nc;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const ProfileSectionTitle('Mi contacto'),
        ProfileOptionGroup(children: [
          if (correo.isNotEmpty)
            ProfileOptionTile(
              icon: Icons.mail_outline_rounded,
              accent: nc.azulA,
              title: 'Correo',
              subtitle: correo,
              // Se cambian en «Editar perfil»
              onTap: () => context.push('/profile/edit'),
            ),
          if (telefono.isNotEmpty)
            ProfileOptionTile(
              icon: Icons.phone_outlined,
              accent: nc.azulA,
              title: 'Teléfono',
              subtitle: telefono,
              onTap: () => context.push('/profile/edit'),
            ),
          for (final e in links)
            ProfileOptionTile(
              icon: _icono(e.key),
              accent: nc.azulA,
              title: _nombre(e.key),
              subtitle: e.value.replaceFirst(RegExp(r'^https?://'), ''),
              trailingIcon: Icons.open_in_new_rounded,
              onTap: () => launchUrl(Uri.parse(e.value),
                  mode: LaunchMode.externalApplication),
            ),
        ]),
      ],
    );
  }

  static IconData _icono(String red) => switch (red) {
        'instagram' => Icons.camera_alt_outlined,
        'facebook' => Icons.facebook_rounded,
        'tiktok' => Icons.music_video_outlined,
        'youtube' => Icons.smart_display_outlined,
        _ => Icons.language_rounded,
      };

  static String _nombre(String red) => switch (red) {
        'instagram' => 'Instagram',
        'facebook' => 'Facebook',
        'tiktok' => 'TikTok',
        'youtube' => 'YouTube',
        _ => 'Sitio web',
      };
}
