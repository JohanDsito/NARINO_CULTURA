import 'package:flutter/material.dart';

import '../../../../../core/theme/nc_theme.dart';
import '../../widgets/auth_fields.dart';
import 'register_rol.dart';

/// Las dos tarjetas para elegir cómo participar: crear y vender, o comprar.
class RolSelector extends StatelessWidget {
  const RolSelector({
    super.key,
    required this.selected,
    required this.onSelected,
    required this.enabled,
  });

  final RegisterRol? selected;
  final ValueChanged<RegisterRol> onSelected;
  final bool enabled;

  @override
  Widget build(BuildContext context) {
    final nc = context.nc;
    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Expanded(
            child: RoleOption(
              emoji: '🎨',
              title: 'Crear y vender',
              description: 'Publica tus obras, subástalas y crea eventos.',
              accent: nc.catalogo,
              selected: selected == RegisterRol.artista,
              onTap: enabled ? () => onSelected(RegisterRol.artista) : null,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: RoleOption(
              emoji: '🛍️',
              title: 'Descubrir y comprar',
              description: 'Compra, puja y asiste a la agenda cultural.',
              accent: nc.tienda,
              selected: selected == RegisterRol.comprador,
              onTap: enabled ? () => onSelected(RegisterRol.comprador) : null,
            ),
          ),
        ],
      ),
    );
  }
}
