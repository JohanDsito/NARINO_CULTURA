import 'package:flutter/material.dart';

import '../../../../../core/theme/nc_theme.dart';
import '../../../../../shared/widgets/design/design.dart';
import 'policy_contact_channel.dart';
import 'policy_paragraph.dart';
import 'policy_section.dart';
import 'politica_contacto.dart';

/// Sección 7: canales para ejercer los derechos (siempre abierta).
class PolicyChannelsSection extends StatelessWidget {
  const PolicyChannelsSection({super.key});

  @override
  Widget build(BuildContext context) {
    final nc = context.nc;
    return PolicySection(
      numero: 7,
      titulo: 'Canales para Ejercer tus Derechos',
      accent: nc.azulA,
      abierta: true,
      children: [
        PolicyContactChannel(
          icon: Icons.mail_outline,
          accent: nc.azulA,
          titulo: 'Correo electrónico',
          texto:
              '$kCorreoPrivacidad\nAsunto: "Solicitud de derechos ARCO — [Tipo]"',
          onTap: () => escribirAPrivacidad(context),
        ),
        PolicyContactChannel(
          icon: Icons.delete_outline,
          accent: nc.oroA,
          titulo: 'Eliminar tu cuenta',
          texto: 'App: Perfil → Configuración → Eliminar cuenta. Web: Perfil → '
              'Zona de peligro.',
          onTap: () => irAEliminarCuenta(context),
        ),
        const SizedBox(height: 6),
        const PolicyParagraph(
            'Para tramitar tu solicitud necesitarás: nombre completo, correo '
            'electrónico registrado y descripción clara del derecho que deseas '
            'ejercer.',
            pequeno: true),
        const SizedBox(height: 14),
        NcPrimaryButton(
          label: 'Ejercer mis derechos',
          icon: Icons.send_outlined,
          onPressed: () => escribirAPrivacidad(context),
        ),
      ],
    );
  }
}
