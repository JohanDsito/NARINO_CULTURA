import 'package:flutter/material.dart';

import '../../core/theme/app_typography.dart';
import '../../core/theme/nc_theme.dart';
import '../widgets/design/nc_tap_target.dart';
import 'definicion_filtros.dart';
import 'filtros_directorio.dart';

/// Bajo el buscador de un directorio (V-0034): «Filtros» abre el panel, cada filtro elegido es una píldora que se
/// quita con la X y «Limpiar» los quita todos.
class FiltrosDirectorioBarra extends StatelessWidget {
  const FiltrosDirectorioBarra({
    super.key,
    required this.definicion,
    required this.filtros,
    required this.accent,
    required this.onAbrir,
    required this.onCambiar,
  });

  final DefinicionFiltros definicion;
  final FiltrosDirectorio filtros;
  final NcAccent accent;
  final VoidCallback onAbrir;
  final ValueChanged<FiltrosDirectorio> onCambiar;

  @override
  Widget build(BuildContext context) {
    final nc = context.nc;
    final activos = filtros.activos;
    final estilo = AppTypography.labelMedium(color: nc.textPrimary)
        .copyWith(fontWeight: FontWeight.w600);

    return SizedBox(
      height: kNcMinTapTarget,
      child: ListView(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 16),
        children: [
          Center(
            child: ActionChip(
              avatar: Icon(Icons.tune_rounded,
                  size: 18,
                  color: activos > 0 ? accent.onFill : nc.textPrimary),
              label: Text(activos > 0 ? 'Filtros · $activos' : 'Filtros'),
              tooltip: activos > 0
                  ? 'Filtros, $activos ${activos == 1 ? 'elegido' : 'elegidos'}'
                  : 'Filtros',
              onPressed: onAbrir,
              backgroundColor: activos > 0 ? accent.fill : nc.bgGlass,
              side: BorderSide(color: activos > 0 ? accent.fill : nc.border),
              labelStyle:
                  activos > 0 ? estilo.copyWith(color: accent.onFill) : estilo,
            ),
          ),
          for (final e in filtros.valores.entries) ...[
            const SizedBox(width: 8),
            Center(
              child: InputChip(
                label: Text(definicion.textoDe(e.key, e.value)),
                onDeleted: () => onCambiar(filtros.con(e.key, null)),
                deleteButtonTooltipMessage:
                    'Quitar ${definicion.textoDe(e.key, e.value)}',
                backgroundColor: accent.tint,
                side: BorderSide(color: accent.fill),
                labelStyle: estilo.copyWith(color: accent.ink),
                deleteIconColor: accent.ink,
              ),
            ),
          ],
          if (!filtros.vacio) ...[
            const SizedBox(width: 8),
            Center(
              child: TextButton(
                onPressed: () => onCambiar(const FiltrosDirectorio()),
                child: const Text('Limpiar'),
              ),
            ),
          ],
        ],
      ),
    );
  }
}
