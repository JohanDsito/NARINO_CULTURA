import 'dart:ui';
import 'package:flutter/material.dart';
import '../../../../../core/theme/nc_theme.dart';
import 'accion_obra.dart';

class MyArtworkMenu extends StatelessWidget {
  const MyArtworkMenu({
    super.key,
    required this.puedeSubastar,
    required this.puedeEliminar,
    required this.onEdit,
    required this.onAuction,
    required this.onDelete,
  });

  /// Solo una obra disponible puede salir a subasta.
  final bool puedeSubastar;

  /// Se puede eliminar una obra disponible o inactiva (pendiente de revisión).
  final bool puedeEliminar;
  final VoidCallback onEdit;
  final VoidCallback onAuction;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final nc = context.nc;
    return ClipOval(
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 10, sigmaY: 10),
        child: Material(
          color: Colors.black.withValues(alpha: 0.35),
          shape: const CircleBorder(),
          child: PopupMenuButton<AccionObra>(
            tooltip: 'Opciones de la obra',
            icon: const Icon(Icons.more_horiz_rounded, color: Colors.white),
            onSelected: (accion) => switch (accion) {
              AccionObra.editar => onEdit(),
              AccionObra.subastar => onAuction(),
              AccionObra.eliminar => onDelete(),
            },
            itemBuilder: (_) => [
              const PopupMenuItem(
                value: AccionObra.editar,
                child: ListTile(
                  leading: Icon(Icons.edit_outlined),
                  title: Text('Editar'),
                ),
              ),
              if (puedeSubastar)
                PopupMenuItem(
                  value: AccionObra.subastar,
                  child: ListTile(
                    leading: Icon(Icons.gavel_rounded, color: nc.subastas.ink),
                    title: const Text('Subastar'),
                  ),
                ),
              if (puedeEliminar)
                PopupMenuItem(
                  value: AccionObra.eliminar,
                  child: ListTile(
                    leading: Icon(Icons.delete_outline_rounded,
                        color: nc.tomateA.ink),
                    title: Text('Eliminar',
                        style: TextStyle(color: nc.tomateA.ink)),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
