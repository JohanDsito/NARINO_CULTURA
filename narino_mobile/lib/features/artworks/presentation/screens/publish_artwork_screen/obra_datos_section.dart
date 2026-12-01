import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../../../shared/widgets/design/design.dart';
import '../../../../../core/constants/limites.dart';
import '../../../../../core/utils/limite_sin_recortar.dart';

/// "Sobre la obra": título y descripción.
class ObraDatosSection extends StatelessWidget {
  const ObraDatosSection({
    super.key,
    required this.titulo,
    required this.descripcion,
    required this.editable,
  });

  final TextEditingController titulo;
  final TextEditingController descripcion;
  final bool editable;

  @override
  Widget build(BuildContext context) {
    return NcFormSection(
      title: 'Sobre la obra',
      children: [
        TextFormField(
          controller: titulo,
          enabled: editable,
          maxLength: Limites.tituloObra,
          textCapitalization: TextCapitalization.sentences,
          decoration: const InputDecoration(
            labelText: 'Título',
            counterText: '',
          ),
          validator: (v) => (v == null || v.trim().isEmpty)
              ? 'Ponle un título a tu obra'
              : null,
        ),
        const SizedBox(height: 14),
        TextFormField(
          controller: descripcion,
          enabled: editable,
          minLines: 4,
          maxLines: 8,
          maxLength: Limites.descripcionObra,
          // TextField sin límite en el backend: un texto anterior más largo no se recorta
          maxLengthEnforcement: MaxLengthEnforcement.none,
          inputFormatters: const [LimiteSinRecortar(Limites.descripcionObra)],
          textCapitalization: TextCapitalization.sentences,
          decoration: const InputDecoration(
            labelText: 'Descripción',
            alignLabelWithHint: true,
            hintText: 'Cuenta la historia, la técnica y qué la hace especial.',
          ),
        ),
      ],
    );
  }
}
