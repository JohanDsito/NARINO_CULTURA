import 'package:flutter/material.dart';

import '../../../../core/theme/nc_theme.dart';

/// Una pregunta de opción única del piloto: el texto, una ficha por opción y su error debajo.
class PilotOptions<T> extends StatelessWidget {
  const PilotOptions({
    super.key,
    required this.pregunta,
    required this.opciones,
    required this.valor,
    required this.onCambio,
    this.error,
  });

  final String pregunta;

  /// El valor y lo que se lee de cada opción.
  final List<(T, String)> opciones;
  final T? valor;
  final ValueChanged<T> onCambio;
  final String? error;

  @override
  Widget build(BuildContext context) {
    final texto = Theme.of(context).textTheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(pregunta, style: texto.titleSmall),
        const SizedBox(height: 6),
        Wrap(
          spacing: 8,
          runSpacing: 4,
          children: [
            for (final (v, etiqueta) in opciones)
              ChoiceChip(label: Text(etiqueta), selected: valor == v, onSelected: (_) => onCambio(v)),
          ],
        ),
        if (error != null) ...[
          const SizedBox(height: 4),
          Text(error!, style: texto.bodySmall?.copyWith(color: context.nc.error)),
        ],
      ],
    );
  }
}
