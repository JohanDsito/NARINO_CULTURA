import 'package:flutter/material.dart';

import '../../../../../core/theme/nc_theme.dart';

/// Menú de una obra musical propia: editar o borrar.
class MusicalWorkAcciones extends StatelessWidget {
  const MusicalWorkAcciones({
    super.key,
    required this.onEditar,
    required this.onBorrar,
  });

  final VoidCallback onEditar;
  final VoidCallback onBorrar;

  @override
  Widget build(BuildContext context) {
    final nc = context.nc;
    return PopupMenuButton<String>(
      tooltip: 'Opciones de la obra',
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
