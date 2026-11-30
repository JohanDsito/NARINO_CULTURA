import 'package:flutter/material.dart';

import '../../../../../core/theme/nc_theme.dart';
import '../../../../../shared/widgets/design/design.dart';

/// Lo que puede hacer quien organiza el evento, como en la web (#259): editarlo mientras está en revisión y
/// borrarlo siempre.
class AccionesOrganizador extends StatelessWidget {
  const AccionesOrganizador({
    super.key,
    required this.publicado,
    required this.onEditar,
    required this.onBorrar,
    this.borrando = false,
  });

  final bool publicado;
  final VoidCallback onEditar;
  final VoidCallback onBorrar;
  final bool borrando;

  @override
  Widget build(BuildContext context) {
    final nc = context.nc;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        NcBanner(
          accent: nc.oroA,
          icon: Icons.edit_calendar_outlined,
          message: publicado
              ? 'Este evento es tuyo. Ya está publicado: puedes borrarlo, pero '
                  'ya no editarlo.'
              : 'Este evento es tuyo y está en revisión. Puedes editarlo o '
                  'borrarlo.',
        ),
        const SizedBox(height: 10),
        Row(
          children: [
            Expanded(
              child: NcSecondaryButton(
                label: borrando ? 'Borrando…' : 'Borrar evento',
                icon: Icons.delete_outline_rounded,
                onPressed: borrando ? null : onBorrar,
              ),
            ),
            if (!publicado) ...[
              const SizedBox(width: 12),
              Expanded(
                child: NcPrimaryButton(
                  label: 'Editar',
                  icon: Icons.edit_outlined,
                  onPressed: borrando ? null : onEditar,
                ),
              ),
            ],
          ],
        ),
      ],
    );
  }
}
