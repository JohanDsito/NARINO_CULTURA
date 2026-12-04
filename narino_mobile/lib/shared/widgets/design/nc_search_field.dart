import 'package:flutter/material.dart';

import '../../../core/theme/nc_theme.dart';

/// Buscador en píldora: lupa, botón para borrar cuando hay texto y borde del acento de la sección al enfocarlo.
/// Lo usan el catálogo, la agenda, el directorio de artistas y los músicos.
class NcSearchField extends StatelessWidget {
  const NcSearchField({
    super.key,
    required this.controller,
    required this.onChanged,
    required this.onClear,
    required this.hintText,
    required this.accent,
    this.fillColor,
  });

  final TextEditingController controller;
  final ValueChanged<String> onChanged;
  final VoidCallback onClear;
  final String hintText;

  /// Color del borde al enfocar: el de la sección.
  final NcAccent accent;

  /// Fondo del campo; sin él, el del tema.
  final Color? fillColor;

  @override
  Widget build(BuildContext context) {
    final nc = context.nc;
    final pill = OutlineInputBorder(
      borderRadius: BorderRadius.circular(99),
      borderSide: BorderSide(color: nc.border),
    );
    return TextField(
      controller: controller,
      onChanged: onChanged,
      textInputAction: TextInputAction.search,
      decoration: InputDecoration(
        hintText: hintText,
        prefixIcon: const Icon(Icons.search_rounded),
        suffixIcon: controller.text.isEmpty
            ? null
            : IconButton(
                tooltip: 'Borrar búsqueda',
                icon: const Icon(Icons.close_rounded),
                onPressed: onClear,
              ),
        fillColor: fillColor,
        contentPadding: const EdgeInsets.symmetric(vertical: 14),
        border: pill,
        enabledBorder: pill,
        focusedBorder: pill.copyWith(borderSide: BorderSide(color: accent.fill, width: 1.5)),
      ),
    );
  }
}
