import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../../../core/theme/app_typography.dart';
import '../../../../../core/theme/nc_theme.dart';

/// Teléfono público del artista (RF44): abre la llamada (`tel:`, solo con dígitos y +). Es el de su cuenta y solo
/// aparece si lo publicó (V-0035); nunca un correo.
class ArtistContacto extends StatelessWidget {
  const ArtistContacto({super.key, required this.telefono});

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
