import 'package:flutter/material.dart';

import '../../../../../core/constants/limites.dart';
import '../../../../../core/utils/glosario.dart';
import 'edit_profile_section.dart';
import 'enlaces.dart';

/// Las plataformas de música del perfil musical: campo del backend, etiqueta y ejemplo. El teléfono y los demás enlaces
/// se escriben una sola vez, en «Contacto y redes» de la cuenta (V-0035).
const _plataformas = [
  ('spotify_url', 'Spotify', 'https://open.spotify.com/...'),
  ('soundcloud_url', 'SoundCloud', 'https://soundcloud.com/...'),
  ('apple_music_url', 'Apple Music', 'https://music.apple.com/...'),
];

/// Lo que se guarda de cada plataforma (#512): el enlace con `https://`. La misma regla de la web.
Map<String, String> enlacesYContactoDelMusico(Map<String, TextEditingController> campos) => {
      for (final (campo, _, _) in _plataformas) campo: normalizarEnlace('', campos[campo]!.text),
    };

/// «Plataformas de música» del perfil musical (#512), con los mismos textos, límites y validación que la web.
class EditProfileMusicLinksSection extends StatelessWidget {
  const EditProfileMusicLinksSection({super.key, required this.campos});

  /// Campo del backend (`spotify_url`, `soundcloud_url`, `apple_music_url`) → su controlador.
  final Map<String, TextEditingController> campos;

  @override
  Widget build(BuildContext context) {
    return EditProfileSection(
      titulo: TextosPerfil.enlacesMusica,
      children: [
        for (final (campo, label, ejemplo) in _plataformas) ...[
          TextFormField(
            key: ValueKey('musica-$campo'),
            controller: campos[campo],
            autocorrect: false,
            keyboardType: TextInputType.url,
            maxLength: Limites.enlace,
            decoration: InputDecoration(labelText: label, hintText: ejemplo, counterText: ''),
            validator: (v) =>
                enlaceValido(normalizarEnlace('', v?.trim() ?? '')) ? null : TextosPerfil.revisaElEnlace,
          ),
          if (campo != _plataformas.last.$1) const SizedBox(height: 12),
        ],
      ],
    );
  }
}
