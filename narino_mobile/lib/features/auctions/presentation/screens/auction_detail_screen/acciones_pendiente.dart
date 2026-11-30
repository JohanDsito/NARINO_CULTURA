import 'package:flutter/material.dart';

import '../../../../../shared/widgets/design/design.dart';

/// Barra inferior del vendedor mientras su subasta está en revisión (PENDIENTE):
/// editarla o cancelarla. Después de aprobada ya no se puede cambiar.
class AccionesSubastaPendiente extends StatelessWidget {
  const AccionesSubastaPendiente({
    super.key,
    required this.onEditar,
    required this.onCancelar,
    this.cancelando = false,
  });

  final VoidCallback onEditar;
  final VoidCallback onCancelar;
  final bool cancelando;

  @override
  Widget build(BuildContext context) {
    return NcGlassBottomBar(
      child: Row(
        children: [
          Expanded(
            child: NcSecondaryButton(
              label: cancelando ? 'Cancelando…' : 'Cancelar subasta',
              icon: Icons.close_rounded,
              onPressed: cancelando ? null : onCancelar,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: NcPrimaryButton(
              label: 'Editar',
              icon: Icons.edit_outlined,
              onPressed: cancelando ? null : onEditar,
            ),
          ),
        ],
      ),
    );
  }
}
