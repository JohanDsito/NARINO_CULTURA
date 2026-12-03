import 'package:flutter/material.dart';

import '../../../../../core/constants/limites.dart';
import '../../../../../core/utils/glosario.dart';
import '../../../../../core/utils/telefono.dart';
import 'edit_profile_section.dart';
import 'enlaces.dart';

enum _Tipo { enlace, usuario, correo, telefono }

/// Un campo de enlaces o contacto del perfil musical.
class _Campo {
  const _Campo(this.campo, this.label, this.ejemplo, this.tipo);
  final String campo;
  final String label;
  final String ejemplo;
  final _Tipo tipo;
}

const _enlaces = [
  _Campo('spotify_url', 'Spotify', 'https://open.spotify.com/...', _Tipo.enlace),
  _Campo('youtube_url', 'YouTube', 'https://youtube.com/...', _Tipo.enlace),
  _Campo('soundcloud_url', 'SoundCloud', 'https://soundcloud.com/...', _Tipo.enlace),
  _Campo('apple_music_url', 'Apple Music', 'https://music.apple.com/...', _Tipo.enlace),
  _Campo('website_url', TextosPerfil.sitioWeb, 'tusitio.com', _Tipo.enlace),
  _Campo('instagram_handle', 'Instagram', '@usuario', _Tipo.usuario),
  _Campo('tiktok_handle', 'TikTok', '@usuario', _Tipo.usuario),
];

const _contacto = [
  _Campo('contact_email', TextosPerfil.correoContacto, 'tu@correo.com', _Tipo.correo),
  _Campo('booking_email', TextosPerfil.correoReservas, 'reservas@correo.com', _Tipo.correo),
  _Campo('phone', TextosPerfil.telefonoOpcional, '+57 300 000 0000', _Tipo.telefono),
];

final _correo = RegExp(r'^[^\s@]+@[^\s@]+\.[^\s@]+$');

/// Lo que se guarda de cada campo (#512): los enlaces con `https://`, lo demás recortado. La misma regla de la web.
Map<String, String> enlacesYContactoDelMusico(Map<String, TextEditingController> campos) => {
      for (final c in [..._enlaces, ..._contacto])
        c.campo: c.tipo == _Tipo.enlace
            ? normalizarEnlace('', campos[c.campo]!.text)
            : campos[c.campo]!.text.trim(),
    };

/// «Música y redes» y «Contacto para presentaciones» del perfil musical (#512), con los mismos textos, límites y
/// validación que la web.
class EditProfileMusicLinksSection extends StatelessWidget {
  const EditProfileMusicLinksSection({super.key, required this.campos});

  /// Campo del backend (`spotify_url`, …, `phone`) → su controlador.
  final Map<String, TextEditingController> campos;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        EditProfileSection(titulo: TextosPerfil.enlacesMusica, children: _campos(_enlaces)),
        const SizedBox(height: 16),
        EditProfileSection(titulo: TextosPerfil.contactoMusica, children: _campos(_contacto)),
      ],
    );
  }

  List<Widget> _campos(List<_Campo> lista) => [
        for (final c in lista) ...[
          TextFormField(
            key: ValueKey('musica-${c.campo}'),
            controller: campos[c.campo],
            autocorrect: false,
            keyboardType: switch (c.tipo) {
              _Tipo.enlace => TextInputType.url,
              _Tipo.correo => TextInputType.emailAddress,
              _Tipo.telefono => TextInputType.phone,
              _Tipo.usuario => TextInputType.text,
            },
            maxLength: switch (c.tipo) {
              _Tipo.enlace => Limites.enlace,
              _Tipo.usuario => Limites.usuarioRed,
              _Tipo.correo => Limites.correo,
              _Tipo.telefono => Limites.telefono,
            },
            decoration: InputDecoration(labelText: c.label, hintText: c.ejemplo, counterText: ''),
            validator: (v) => _error(c.tipo, v?.trim() ?? ''),
          ),
          if (c != lista.last) const SizedBox(height: 12),
        ],
      ];

  static String? _error(_Tipo tipo, String v) => switch (tipo) {
        _Tipo.enlace => enlaceValido(normalizarEnlace('', v)) ? null : TextosPerfil.revisaElEnlace,
        _Tipo.correo => v.isEmpty || _correo.hasMatch(v) ? null : TextosPerfil.revisaElCorreo,
        _Tipo.telefono => validarTelefono(v),
        _Tipo.usuario => null,
      };
}
