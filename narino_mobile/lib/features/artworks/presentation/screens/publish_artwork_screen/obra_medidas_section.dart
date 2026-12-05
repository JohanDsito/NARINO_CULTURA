import 'package:flutter/material.dart';

import '../../../../../shared/widgets/design/design.dart';
import '../../../domain/medidas.dart';

/// «Medidas para el envío» (V-0037): alto, ancho, fondo, peso y si es frágil. Opcionales: con alto y ancho, el
/// backend escribe las dimensiones solo.
class ObraMedidasSection extends StatelessWidget {
  const ObraMedidasSection({
    super.key,
    required this.alto,
    required this.ancho,
    required this.fondo,
    required this.peso,
    required this.fragil,
    required this.editable,
    required this.onFragil,
  });

  final TextEditingController alto;
  final TextEditingController ancho;
  final TextEditingController fondo;
  final TextEditingController peso;
  final bool fragil;
  final bool editable;
  final ValueChanged<bool> onFragil;

  Widget _campo(TextEditingController controller, String label, String? Function(String?) validar) => Expanded(
        child: TextFormField(
          controller: controller,
          enabled: editable,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          decoration: InputDecoration(labelText: label, errorMaxLines: 3),
          validator: validar,
        ),
      );

  @override
  Widget build(BuildContext context) => NcFormSection(
        title: 'Medidas para el envío (opcional)',
        hint: 'Ayudan a empacarla y a cotizar el envío. Con alto y ancho, las dimensiones se escriben solas.',
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _campo(alto, 'Alto (cm)', errorDeCentimetros),
              const SizedBox(width: 12),
              _campo(ancho, 'Ancho (cm)', errorDeCentimetros),
            ],
          ),
          const SizedBox(height: 14),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _campo(fondo, 'Fondo (cm)', errorDeCentimetros),
              const SizedBox(width: 12),
              _campo(peso, 'Peso (kg)', errorDeKilos),
            ],
          ),
          const SizedBox(height: 8),
          Material(
            type: MaterialType.transparency,
            child: CheckboxListTile(
              value: fragil,
              onChanged: editable ? (v) => onFragil(v == true) : null,
              contentPadding: EdgeInsets.zero,
              controlAffinity: ListTileControlAffinity.leading,
              title: const Text('Es frágil (vidrio, cerámica, piezas que se quiebran)'),
            ),
          ),
        ],
      );
}
