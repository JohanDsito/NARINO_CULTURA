import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../../../core/theme/app_typography.dart';
import '../../../../../core/theme/nc_theme.dart';

/// Contacto público del artista (RF42): el correo abre el correo del teléfono (`mailto:`) y el teléfono, la llamada
/// (`tel:`, solo con dígitos y +).
class ArtistContacto extends StatelessWidget {
  const ArtistContacto({super.key, required this.correo, required this.telefono});

  final String correo;
  final String telefono;

  Future<void> _abrir(BuildContext context, Uri uri, String error) async {
    final messenger = ScaffoldMessenger.of(context);
    if (!await launchUrl(uri)) {
      messenger
        ..clearSnackBars()
        ..showSnackBar(SnackBar(content: Text(error)));
    }
  }

  @override
  Widget build(BuildContext context) {
    final nc = context.nc;
    final digitos = telefono.replaceAll(RegExp(r'[^\d+]'), '');
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('Contacto', style: AppTypography.displaySemiBold(color: nc.textPrimary)),
        if (correo.isNotEmpty)
          ListTile(
            contentPadding: EdgeInsets.zero,
            leading: Icon(Icons.mail_outline_rounded, color: nc.azul),
            title: Text(correo),
            onTap: () => _abrir(context, Uri(scheme: 'mailto', path: correo),
                'No se pudo abrir el correo.'),
          ),
        if (digitos.isNotEmpty)
          ListTile(
            contentPadding: EdgeInsets.zero,
            leading: Icon(Icons.phone_outlined, color: nc.azul),
            title: Text(telefono),
            onTap: () => _abrir(context, Uri(scheme: 'tel', path: digitos),
                'No se pudo abrir la llamada.'),
          ),
      ],
    );
  }
}
