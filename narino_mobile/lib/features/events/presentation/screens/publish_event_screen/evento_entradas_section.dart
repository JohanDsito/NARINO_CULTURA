import 'package:flutter/material.dart';

import '../../../../../shared/widgets/design/design.dart';
import '../../../../../core/constants/limites.dart';

/// "Entradas (opcional)": enlace donde se compran. El servidor solo acepta http(s).
class EventoEntradasSection extends StatelessWidget {
  const EventoEntradasSection({super.key, required this.entradas});

  final TextEditingController entradas;

  /// `null` si está vacío o es un enlace http(s) con dominio.
  static String? validar(String? v) {
    final t = v?.trim() ?? '';
    if (t.isEmpty) return null;
    final uri = Uri.tryParse(t);
    final ok = uri != null &&
        (uri.scheme == 'http' || uri.scheme == 'https') &&
        uri.host.isNotEmpty;
    return ok ? null : 'Debe empezar por https://';
  }

  @override
  Widget build(BuildContext context) {
    return NcFormSection(
      title: 'Entradas (opcional)',
      hint: 'Si vendes entradas, pega el enlace y aparecerá el botón '
          '"Comprar entradas" en el evento.',
      children: [
        TextFormField(
          controller: entradas,
          keyboardType: TextInputType.url,
          maxLength: Limites.enlaceEntradas,
          decoration: const InputDecoration(
            labelText: 'Enlace para comprar entradas',
            hintText: 'https://…',
            prefixIcon: Icon(Icons.confirmation_number_outlined),
            counterText: '',
          ),
          validator: validar,
        ),
      ],
    );
  }
}
