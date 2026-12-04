import 'package:flutter/material.dart';

import 'edit_profile_section.dart';

/// "Oficios y servicios" (RF41): se agregan uno por uno y se quitan desde su etiqueta. Hasta 10.
class EditProfileServicesSection extends StatefulWidget {
  const EditProfileServicesSection({
    super.key,
    required this.servicios,
    required this.onAgregar,
    required this.onQuitar,
  });

  static const maximo = 10;

  final List<String> servicios;
  final ValueChanged<String> onAgregar;
  final ValueChanged<String> onQuitar;

  @override
  State<EditProfileServicesSection> createState() => _EditProfileServicesSectionState();
}

class _EditProfileServicesSectionState extends State<EditProfileServicesSection> {
  final _nuevo = TextEditingController();

  @override
  void dispose() {
    _nuevo.dispose();
    super.dispose();
  }

  void _agregar() {
    final texto = _nuevo.text.trim();
    if (texto.isEmpty) return;
    widget.onAgregar(texto);
    _nuevo.clear();
  }

  @override
  Widget build(BuildContext context) {
    final lleno = widget.servicios.length >= EditProfileServicesSection.maximo;
    return EditProfileSection(
      titulo: 'Oficios y servicios',
      subtitulo: 'Lo que haces o enseñas: carpintería, barniz de Pasto, talleres… Hasta '
          '${EditProfileServicesSection.maximo}.',
      children: [
        Row(
          children: [
            Expanded(
              child: TextField(
                controller: _nuevo,
                enabled: !lleno,
                textInputAction: TextInputAction.done,
                onSubmitted: (_) => _agregar(),
                decoration: const InputDecoration(labelText: 'Oficio o servicio'),
              ),
            ),
            const SizedBox(width: 8),
            TextButton(onPressed: lleno ? null : _agregar, child: const Text('Agregar')),
          ],
        ),
        if (widget.servicios.isNotEmpty) ...[
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final s in widget.servicios)
                InputChip(
                  label: Text(s),
                  onDeleted: () => widget.onQuitar(s),
                  deleteButtonTooltipMessage: 'Quitar $s',
                ),
            ],
          ),
        ],
      ],
    );
  }
}
