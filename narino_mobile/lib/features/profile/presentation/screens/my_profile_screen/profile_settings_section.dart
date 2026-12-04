import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../../../core/router/rutas_abiertas.dart';
import '../../../../../core/theme/nc_theme.dart';
import 'profile_option_group.dart';
import 'profile_option_tile.dart';
import 'profile_section_title.dart';
import 'theme_mode_option.dart';

/// "Configuración": tema, privacidad y seguridad de la cuenta.
class ProfileSettingsSection extends StatelessWidget {
  const ProfileSettingsSection({super.key});

  @override
  Widget build(BuildContext context) {
    final nc = context.nc;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const ProfileSectionTitle('Configuración'),
        ProfileOptionGroup(children: [
          const ThemeModeOption(),
          ProfileOptionTile(
            icon: Icons.shield_outlined,
            accent: nc.successA,
            title: 'Privacidad',
            subtitle: 'Cómo cuidamos tus datos',
            onTap: () => context.push('/profile/privacy'),
          ),
          ProfileOptionTile(
            icon: Icons.gavel_rounded,
            accent: nc.azulA,
            title: 'Términos y condiciones',
            subtitle: 'Cómo funciona comprar y vender',
            onTap: () => context.push(kRutaTerminos),
          ),
          ProfileOptionTile(
            icon: Icons.key_rounded,
            accent: nc.oroA,
            title: 'Cambiar contraseña',
            subtitle: 'Usa una clave nueva y segura',
            onTap: () => context.push('/profile/password'),
          ),
          ProfileOptionTile(
            icon: Icons.delete_outline_rounded,
            accent: nc.tomateA,
            title: 'Eliminar cuenta',
            subtitle: 'Borra tu cuenta de forma permanente',
            danger: true,
            onTap: () => context.push('/profile/delete-account'),
          ),
        ]),
      ],
    );
  }
}
