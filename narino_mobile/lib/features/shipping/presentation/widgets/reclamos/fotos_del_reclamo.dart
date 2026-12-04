import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../../../core/theme/app_typography.dart';
import '../../../../../core/theme/nc_theme.dart';
import '../enlace_seguro.dart';

/// Las fotos de un reclamo: cada una se abre completa fuera de la app. Solo enlaces http(s), como en la web.
class FotosDelReclamo extends StatelessWidget {
  const FotosDelReclamo({super.key, required this.fotos, required this.nombre});

  final List<String> fotos;

  /// «Fotos del comprador», «Tus fotos»…
  final String nombre;

  @override
  Widget build(BuildContext context) {
    final enlaces = [for (final f in fotos) enlaceSeguro(f)].whereType<Uri>().toList();
    if (enlaces.isEmpty) return const SizedBox.shrink();
    return Wrap(
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        Text('$nombre:', style: AppTypography.bodySmall(color: context.nc.textSecondary)),
        for (final (i, enlace) in enlaces.indexed)
          TextButton(
            onPressed: () => launchUrl(enlace, mode: LaunchMode.externalApplication),
            child: Text('Foto ${i + 1}'),
          ),
      ],
    );
  }
}
