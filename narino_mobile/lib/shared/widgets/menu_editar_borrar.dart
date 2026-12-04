import 'package:flutter/material.dart';

import '../../core/theme/nc_theme.dart';

/// Menú "Editar / Borrar" de algo propio: una obra musical, un elemento de «Fotos y videos»…
class MenuEditarBorrar extends StatelessWidget {
  const MenuEditarBorrar({
    super.key,
    required this.tooltip,
    required this.onEditar,
    required this.onBorrar,
  });

  /// Nombre accesible del botón, p. ej. "Opciones de la obra".
  final String tooltip;
  final VoidCallback onEditar;
  final VoidCallback onBorrar;

  @override
  Widget build(BuildContext context) {
    final nc = context.nc;
    return PopupMenuButton<String>(
      tooltip: tooltip,
      icon: Icon(Icons.more_vert_rounded, color: nc.textSecondary),
      onSelected: (v) => v == 'editar' ? onEditar() : onBorrar(),
      itemBuilder: (_) => [
        const PopupMenuItem(
          value: 'editar',
          child: ListTile(
            leading: Icon(Icons.edit_outlined),
            title: Text('Editar'),
            contentPadding: EdgeInsets.zero,
          ),
        ),
        PopupMenuItem(
          value: 'borrar',
          child: ListTile(
            leading: Icon(Icons.delete_outline_rounded, color: nc.tomateA.ink),
            title: Text('Borrar', style: TextStyle(color: nc.tomateA.ink)),
            contentPadding: EdgeInsets.zero,
          ),
        ),
      ],
    );
  }
}
