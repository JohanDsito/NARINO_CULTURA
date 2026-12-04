import 'package:flutter/material.dart';

import '../../../../../core/utils/glosario.dart';
import 'edit_profile_section.dart';

/// "Tipo de perfil" (RF41): creador individual o taller. El teléfono y los enlaces del perfil público se escriben en
/// «Contacto y redes» de la cuenta (V-0035).
class EditProfileContactSection extends StatelessWidget {
  const EditProfileContactSection({
    super.key,
    required this.tipoPerfil,
    required this.onTipo,
  });

  final String tipoPerfil;
  final ValueChanged<String> onTipo;

  @override
  Widget build(BuildContext context) {
    return EditProfileSection(
      titulo: 'Tipo de perfil',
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
      ],
    );
  }
}
