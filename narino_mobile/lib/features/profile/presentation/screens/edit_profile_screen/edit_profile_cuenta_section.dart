import 'package:flutter/material.dart';

import '../../../../../core/utils/glosario.dart';
import 'edit_profile_links_section.dart';
import 'edit_profile_telefono_field.dart';

/// «Contacto y redes» de la cuenta del gestor cultural y del artista (#512, #518), los únicos roles que los publican:
/// el teléfono opcional, los enlaces y el interruptor «Mostrar mi contacto y mis enlaces en público», apagado por
/// defecto. El comprador y el administrador no la ven: su teléfono está en «Sobre ti».
class EditProfileCuentaSection extends StatelessWidget {
  const EditProfileCuentaSection({
    super.key,
    required this.telefono,
    required this.telefonoGuardado,
    required this.redes,
    required this.publico,
    required this.onPublico,
  });

  final TextEditingController telefono;
  final String telefonoGuardado;

  /// Los enlaces de la cuenta; vacío para el artista, que tiene los de su perfil en «Tus redes».
  final Map<String, TextEditingController> redes;
  final bool publico;
  final ValueChanged<bool> onPublico;

  @override
  Widget build(BuildContext context) {
    return EditProfileLinksSection(
      titulo: TextosPerfil.contactoYRedes,
      links: redes,
      antes: [
        EditProfileTelefonoField(controller: telefono, guardado: telefonoGuardado),
        const SizedBox(height: 12),
      ],
      extra: [
        const SizedBox(height: 12),
        // Material propio: la tarjeta tiene fondo y taparía el efecto al tocar
        Material(
          type: MaterialType.transparency,
          child: SwitchListTile(
            contentPadding: EdgeInsets.zero,
            value: publico,
            onChanged: onPublico,
            title: const Text(TextosPerfil.mostrarContactoPublico),
            subtitle: const Text(TextosPerfil.ayudaContactoPublico),
          ),
        ),
      ],
    );
  }
}
