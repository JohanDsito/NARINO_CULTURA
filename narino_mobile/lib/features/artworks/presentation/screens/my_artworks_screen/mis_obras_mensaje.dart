import 'package:flutter/material.dart';

import '../../../../../core/theme/nc_theme.dart';
import '../../../../../shared/widgets/design/design.dart';

/// Tarjeta grande para "aún no hay obras" o "algo salió mal", con acción.
/// Es desplazable para que funcione el gesto de recargar.
class MisObrasMensaje extends StatelessWidget {
  const MisObrasMensaje({
    super.key,
    required this.icon,
    required this.accent,
    required this.title,
    required this.text,
    required this.action,
    required this.onAction,
  });

  final IconData icon;
  final NcAccent accent;
  final String title;
  final String text;
  final String action;
  final VoidCallback onAction;

  @override
  Widget build(BuildContext context) {
    return ListView(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.all(16),
      children: [
        const SizedBox(height: 40),
        NcEmptyState(
          icon: icon,
          accent: accent,
          title: title,
          message: text,
          actionLabel: action,
          onAction: onAction,
          padding: EdgeInsets.zero,
        ),
      ],
    );
  }
}
