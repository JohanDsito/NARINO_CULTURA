import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../../../core/theme/nc_theme.dart';
import '../../../../../core/utils/glosario.dart';
import '../../../domain/profile_model.dart';
import 'musician_profile_option.dart';
import 'profile_option_group.dart';
import 'profile_option_tile.dart';
import 'profile_section_title.dart';

/// "Mi contenido" (y "Mi música" si es músico): solo para artistas.
class ProfileContentSection extends StatelessWidget {
  const ProfileContentSection({
    super.key,
    required this.profile,
    required this.esMusico,
  });

  final ProfileModel? profile;
  final bool esMusico;

  @override
  Widget build(BuildContext context) {
    final nc = context.nc;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const ProfileSectionTitle('Mi contenido'),
        ProfileOptionGroup(children: [
          if (!esMusico)
            ProfileOptionTile(
              icon: Icons.palette_outlined,
              accent: nc.catalogo,
              title: 'Mis obras',
              subtitle: 'Publica, edita y subasta tus obras',
              onTap: () => context.push('/profile/my-artworks'),
            ),
          if (!esMusico)
            ProfileOptionTile(
              icon: Icons.photo_library_outlined,
              accent: nc.catalogo,
              title: 'Fotos y videos',
              subtitle: 'Tu proceso, exposiciones y presentaciones',
              onTap: () => context.push('/profile/portfolio'),
            ),
          ProfileOptionTile(
            icon: Icons.trending_up_rounded,
            accent: nc.oroA,
            title: 'Mis ventas',
            subtitle: 'Lo que has vendido y cuánto has ganado',
            onTap: () => context.push('/marketplace/sales'),
          ),
          if (!esMusico) ...[
            ProfileOptionTile(
              icon: Icons.account_balance_wallet_outlined,
              accent: nc.oroA,
              title: 'Mis pagos',
              subtitle: 'Lo que te corresponde de tus ventas y cuándo te lo pagamos',
              onTap: () => context.push('/profile/payouts'),
            ),
            ProfileOptionTile(
              icon: Icons.account_balance_outlined,
              accent: nc.oroA,
              title: 'Datos de pago',
              subtitle: 'Tu cuenta bancaria o tu Nequi para recibir los pagos',
              onTap: () => context.push('/profile/payout-account'),
            ),
            ProfileOptionTile(
              icon: Icons.local_shipping_outlined,
              accent: nc.oroA,
              title: TextosEntrega.envios,
              subtitle: 'Cómo entregas tus obras y cuánto cobras',
              onTap: () => context.push('/profile/shipping'),
            ),
          ],
          if (profile?.disciplina.trim().isNotEmpty == true)
            ProfileOptionTile(
              icon: Icons.insights_rounded,
              accent: nc.azulA,
              title: 'Mis estadísticas',
              subtitle: 'Visitas, seguidores e ingresos',
              onTap: () => context.push('/profile/stats'),
            ),
        ]),
        if (esMusico) ...[
          const ProfileSectionTitle('Mi música'),
          const ProfileOptionGroup(children: [MusicianProfileOption()]),
        ],
      ],
    );
  }
}
