import 'package:flutter/material.dart';

import '../../../../../core/theme/app_typography.dart';
import '../../../../../core/theme/nc_theme.dart';
import '../../../../../shared/widgets/design/design.dart';

/// Estado final de "Tengo un código": la clave quedó cambiada.
class ResetPasswordDone extends StatelessWidget {
  const ResetPasswordDone({super.key, required this.onLogin});

  final VoidCallback onLogin;

  @override
  Widget build(BuildContext context) {
    final nc = context.nc;
    return Column(
      key: const ValueKey('done'),
      children: [
        NcAccentIcon(
          icon: Icons.lock_reset_rounded,
          accent: nc.successA,
          size: 76,
          glow: true,
        ),
        const SizedBox(height: 18),
        Text(
          '¡Contraseña actualizada!',
          textAlign: TextAlign.center,
          style: AppTypography.displaySemiBold(color: nc.textPrimary),
        ),
        const SizedBox(height: 8),
        Text(
          'Ya puedes iniciar sesión con tu contraseña nueva.',
          textAlign: TextAlign.center,
          style: AppTypography.bodyMedium(color: nc.textSecondary),
        ),
        const SizedBox(height: 22),
        NcPrimaryButton(
          label: 'Iniciar sesión',
          icon: Icons.login_rounded,
          onPressed: onLogin,
        ),
      ],
    );
  }
}
