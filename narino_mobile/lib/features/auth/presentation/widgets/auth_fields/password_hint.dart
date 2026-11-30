import 'package:flutter/material.dart';

import '../../../../../core/theme/app_typography.dart';
import '../../../../../core/theme/nc_theme.dart';
import '../../../domain/password_rules.dart';

/// Pista de la regla de clave (NIST SP 800-63B): entre 8 y 128 caracteres.
/// No pide mayúsculas, números ni símbolos; lo demás lo valida el servidor.
class PasswordHint extends StatelessWidget {
  const PasswordHint({super.key, required this.password});

  final String password;

  @override
  Widget build(BuildContext context) {
    final nc = context.nc;
    final cumple = PasswordRules.cumple(password);
    return Semantics(
      label: cumple
          ? 'Contraseña con largo válido'
          : 'La contraseña debe tener entre 8 y 128 caracteres',
      excludeSemantics: true,
      child: Row(
        children: [
          Icon(
            cumple
                ? Icons.check_circle_rounded
                : Icons.radio_button_unchecked_rounded,
            size: 14,
            color: cumple ? nc.successA.ink : nc.textMuted,
          ),
          const SizedBox(width: 4),
          Text(
            'Entre ${PasswordRules.min} y ${PasswordRules.max} caracteres',
            style: AppTypography.bodySmall(
                color: cumple ? nc.textPrimary : nc.textSecondary),
          ),
        ],
      ),
    );
  }
}
