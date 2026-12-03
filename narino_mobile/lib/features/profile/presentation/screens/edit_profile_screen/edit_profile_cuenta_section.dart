import 'package:flutter/material.dart';

import '../../../../../core/constants/limites.dart';
import '../../../../../core/utils/glosario.dart';
import '../../../../../core/utils/telefono.dart';
import 'edit_profile_links_section.dart';

/// «Contacto y redes» de la cuenta, para todos los roles (#512): el teléfono opcional, los enlaces y, para quien
/// organiza eventos ([publica]), el interruptor «Mostrar mi contacto y mis enlaces en público», apagado por defecto.
class EditProfileCuentaSection extends StatelessWidget {
  const EditProfileCuentaSection({
    super.key,
    required this.telefono,
    required this.telefonoGuardado,
    required this.redes,
    required this.publica,
    required this.publico,
    required this.onPublico,
  });

  final TextEditingController telefono;

  /// El teléfono que ya tenía: si no lo cambia no se valida (una cuenta vieja fuera de la regla puede guardar el resto).
  final String telefonoGuardado;
  final Map<String, TextEditingController> redes;
  final bool publica;
  final bool publico;
  final ValueChanged<bool> onPublico;

  @override
  Widget build(BuildContext context) {
    return EditProfileLinksSection(
      titulo: TextosPerfil.contactoYRedes,
      links: redes,
      antes: [
        TextFormField(
          controller: telefono,
          keyboardType: TextInputType.phone,
          maxLength: Limites.telefono,
          decoration: const InputDecoration(
            labelText: TextosPerfil.telefonoOpcional,
            prefixIcon: Icon(Icons.phone_outlined),
            counterText: '',
          ),
          validator: (v) => v?.trim() == telefonoGuardado ? null : validarTelefono(v),
        ),
        const SizedBox(height: 12),
      ],
      extra: [
        const SizedBox(height: 12),
        if (publica)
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
          )
        else
          Text(TextosPerfil.ayudaContactoPrivado, style: Theme.of(context).textTheme.bodySmall),
      ],
    );
  }
}
