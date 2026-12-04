import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/theme/app_typography.dart';
import '../../../../core/theme/nc_theme.dart';
import '../../domain/direccion_model.dart';

/// «¿A dónde te la enviamos?»: una de «Mis direcciones», o una nueva. Solo cuenta para el envío por transportadora.
class DireccionDeEntrega extends StatelessWidget {
  const DireccionDeEntrega({
    super.key,
    required this.direcciones,
    required this.elegida,
    required this.onChanged,
    this.habilitada = true,
  });

  final List<DireccionModel> direcciones;

  /// El id de la elegida, o null.
  final String? elegida;
  final ValueChanged<String> onChanged;
  final bool habilitada;

  Future<void> _agregar(BuildContext context) async {
    final nueva = await context.push<DireccionModel>('/profile/addresses/form');
    if (nueva != null) onChanged(nueva.id);
  }

  @override
  Widget build(BuildContext context) {
    final nc = context.nc;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (direcciones.isEmpty)
          Text('Para recibirla por transportadora, agrega una dirección.',
              style: AppTypography.bodyMedium(color: nc.textSecondary))
        else
          DropdownButtonFormField<String>(
            initialValue: elegida,
            isExpanded: true,
            decoration: const InputDecoration(labelText: '¿A dónde te la enviamos?'),
            items: [
              for (final d in direcciones)
                DropdownMenuItem(value: d.id, child: Text(d.resumen, overflow: TextOverflow.ellipsis)),
            ],
            onChanged: habilitada ? (v) => onChanged(v!) : null,
          ),
        TextButton.icon(
          onPressed: habilitada ? () => _agregar(context) : null,
          icon: const Icon(Icons.add_location_alt_outlined),
          label: const Text('Agregar dirección'),
        ),
      ],
    );
  }
}
