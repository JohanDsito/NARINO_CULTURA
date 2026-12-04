import 'package:flutter/material.dart';

import '../../../../../shared/widgets/design/design.dart';
import 'colaborador_editable.dart';
import 'edit_profile_section.dart';

/// "Colaboradores del taller" (RF41): nombre, oficio y, si tiene, el enlace de su perfil. Hasta 30.
class EditProfileMembersSection extends StatelessWidget {
  const EditProfileMembersSection({
    super.key,
    required this.colaboradores,
    required this.onAgregar,
    required this.onQuitar,
    this.error,
  });

  static const maximo = 30;

  final List<ColaboradorEditable> colaboradores;
  final VoidCallback onAgregar;
  final ValueChanged<int> onQuitar;

  /// «Cada colaborador necesita nombre y oficio.» cuando falta alguno al guardar.
  final String? error;

  @override
  Widget build(BuildContext context) {
    return EditProfileSection(
      titulo: 'Colaboradores del taller',
      subtitulo: 'Quienes trabajan contigo. Si tienen perfil en Nariño Cultura, pega su enlace.',
      children: [
        if (error != null) ...[
          NcBanner.error(context, error!),
          const SizedBox(height: 12),
        ],
        for (final (i, c) in colaboradores.indexed) ...[
          Row(
            children: [
              Expanded(
                child: Text('Colaborador ${i + 1}',
                    style: Theme.of(context).textTheme.labelLarge),
              ),
              IconButton(
                tooltip: 'Quitar colaborador ${i + 1}',
                icon: const Icon(Icons.close_rounded),
                onPressed: () => onQuitar(i),
              ),
            ],
          ),
          TextFormField(
            controller: c.nombre,
            decoration: const InputDecoration(labelText: 'Nombre'),
          ),
          const SizedBox(height: 8),
          TextFormField(
            controller: c.oficio,
            decoration: const InputDecoration(labelText: 'Oficio'),
          ),
          const SizedBox(height: 8),
          TextFormField(
            controller: c.enlace,
            keyboardType: TextInputType.url,
            autocorrect: false,
            decoration: const InputDecoration(labelText: 'Enlace de su perfil (opcional)'),
          ),
          const SizedBox(height: 16),
        ],
        Align(
          alignment: Alignment.centerLeft,
          child: TextButton.icon(
            onPressed: colaboradores.length >= maximo ? null : onAgregar,
            icon: const Icon(Icons.person_add_alt_1_outlined),
            label: const Text('Agregar colaborador'),
          ),
        ),
      ],
    );
  }
}
