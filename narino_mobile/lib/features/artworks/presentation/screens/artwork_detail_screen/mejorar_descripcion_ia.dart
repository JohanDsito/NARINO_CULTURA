import 'package:flutter/material.dart';

import '../../../../../shared/widgets/design/design.dart';

/// Botón "Mejorar descripción con IA" del detalle (solo para el dueño de una
/// obra disponible). Mientras [cargando] queda deshabilitado.
class MejorarDescripcionIa extends StatelessWidget {
  const MejorarDescripcionIa({
    super.key,
    required this.cargando,
    required this.onPressed,
  });

  final bool cargando;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return NcSecondaryButton(
      icon: Icons.auto_awesome_outlined,
      label: cargando ? 'Mejorando con IA…' : 'Mejorar descripción con IA',
      onPressed: cargando ? null : onPressed,
    );
  }
}
