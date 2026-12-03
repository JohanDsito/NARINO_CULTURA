import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../../../core/theme/app_typography.dart';
import '../../../../../core/theme/nc_theme.dart';
import '../../../../../core/utils/glosario.dart';
import '../../../../profile/presentation/screens/artist_public_profile_screen/artist_links_wrap.dart';
import '../../../domain/event_model.dart';

/// «Organiza: nombre» con los enlaces y el teléfono que el organizador publicó (#512). El teléfono abre la llamada.
class EventoOrganiza extends StatelessWidget {
  const EventoOrganiza({super.key, required this.organizador});

  final OrganizadorEvento organizador;

  Future<void> _llamar(BuildContext context, String digitos) async {
    final messenger = ScaffoldMessenger.of(context);
    if (!await launchUrl(Uri(scheme: 'tel', path: digitos))) {
      messenger
        ..clearSnackBars()
        ..showSnackBar(const SnackBar(content: Text('No se pudo abrir la llamada.')));
    }
  }

  @override
  Widget build(BuildContext context) {
    final nc = context.nc;
    final digitos = organizador.telefono.replaceAll(RegExp(r'[^\d+]'), '');
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text.rich(
          TextSpan(children: [
            const TextSpan(
              text: '${TextosPerfil.organiza}: ',
              style: TextStyle(fontWeight: FontWeight.w700),
            ),
            TextSpan(text: organizador.nombre),
          ]),
          style: AppTypography.bodyLarge(color: nc.textPrimary).copyWith(fontSize: 15),
        ),
        if (organizador.enlaces.isNotEmpty) ...[
          const SizedBox(height: 10),
          ArtistLinksWrap(links: organizador.enlaces.entries.toList()),
        ],
        if (digitos.isNotEmpty)
          ListTile(
            contentPadding: EdgeInsets.zero,
            leading: Icon(Icons.phone_outlined, color: nc.azul),
            title: Text(organizador.telefono),
            onTap: () => _llamar(context, digitos),
          ),
      ],
    );
  }
}
