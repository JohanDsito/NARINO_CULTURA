import 'package:flutter/material.dart';

import '../../../../../core/utils/glosario.dart';
import 'edit_profile_section.dart';

/// "Tipo de perfil y contacto" (RF41 y RF42): creador individual o taller, y el correo y el teléfono que se muestran en
/// el perfil público.
class EditProfileContactSection extends StatelessWidget {
  const EditProfileContactSection({
    super.key,
    required this.tipoPerfil,
    required this.onTipo,
    required this.correo,
    required this.telefono,
  });

  final String tipoPerfil;
  final ValueChanged<String> onTipo;
  final TextEditingController correo;
  final TextEditingController telefono;

  @override
  Widget build(BuildContext context) {
    return EditProfileSection(
      titulo: 'Tipo de perfil y contacto',
      children: [
        Text('Tipo de perfil', style: Theme.of(context).textTheme.labelLarge),
        const SizedBox(height: 8),
        SegmentedButton<String>(
          segments: [
            for (final valor in Glosario.perfil.keys)
              ButtonSegment(value: valor, label: Text(Glosario.perfilEtiqueta(valor))),
          ],
          selected: {Glosario.perfil.containsKey(tipoPerfil) ? tipoPerfil : 'INDIVIDUAL'},
          showSelectedIcon: false,
          onSelectionChanged: (s) => onTipo(s.first),
        ),
        const SizedBox(height: 16),
        TextFormField(
          controller: correo,
          keyboardType: TextInputType.emailAddress,
          autocorrect: false,
          decoration: const InputDecoration(
            labelText: 'Correo de contacto',
            prefixIcon: Icon(Icons.mail_outline_rounded),
          ),
        ),
        const SizedBox(height: 12),
        TextFormField(
          controller: telefono,
          keyboardType: TextInputType.phone,
          decoration: const InputDecoration(
            labelText: 'Teléfono de contacto',
            prefixIcon: Icon(Icons.phone_outlined),
          ),
        ),
      ],
    );
  }
}
