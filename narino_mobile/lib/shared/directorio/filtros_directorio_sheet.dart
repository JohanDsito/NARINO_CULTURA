import 'package:flutter/material.dart';

import '../../core/theme/app_typography.dart';
import '../../core/theme/nc_theme.dart';
import '../widgets/design/design.dart';
import 'definicion_filtros.dart';
import 'filtros_directorio.dart';

/// Panel de filtros de un directorio (V-0034): el orden, los desplegables y el interruptor. Los cambios se
/// aplican con «Ver resultados»; «Limpiar» los quita todos de una vez.
class FiltrosDirectorioSheet extends StatefulWidget {
  const FiltrosDirectorioSheet({
    super.key,
    required this.definicion,
    required this.filtros,
    required this.accent,
    required this.onAplicar,
  });

  final DefinicionFiltros definicion;
  final FiltrosDirectorio filtros;
  final NcAccent accent;
  final ValueChanged<FiltrosDirectorio> onAplicar;

  static Future<void> abrir(
    BuildContext context, {
    required DefinicionFiltros definicion,
    required FiltrosDirectorio filtros,
    required NcAccent accent,
    required ValueChanged<FiltrosDirectorio> onAplicar,
  }) =>
      showModalBottomSheet<void>(
        context: context,
        isScrollControlled: true,
        useSafeArea: true,
        builder: (_) => FiltrosDirectorioSheet(
          definicion: definicion,
          filtros: filtros,
          accent: accent,
          onAplicar: onAplicar,
        ),
      );

  @override
  State<FiltrosDirectorioSheet> createState() => _FiltrosDirectorioSheetState();
}

class _FiltrosDirectorioSheetState extends State<FiltrosDirectorioSheet> {
  late FiltrosDirectorio _filtros = widget.filtros;

  void _cerrarCon(FiltrosDirectorio filtros) {
    widget.onAplicar(filtros);
    Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    final nc = context.nc;
    final d = widget.definicion;
    final orden = _filtros[FiltrosDirectorio.orden] ?? '';

    Widget seccion(String titulo) => Padding(
          padding: const EdgeInsets.only(top: 22, bottom: 10),
          child: Text(titulo,
              style: AppTypography.labelSemiBold(color: nc.textPrimary)
                  .copyWith(fontSize: 14)),
        );

    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Center(
            child: Container(
              width: 40,
              height: 5,
              decoration: BoxDecoration(
                color: nc.textMuted.withValues(alpha: 0.4),
                borderRadius: BorderRadius.circular(99),
              ),
            ),
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              Expanded(
                child: Text('Filtros',
                    style: AppTypography.displayBold(color: nc.textPrimary)),
              ),
              if (!widget.filtros.vacio)
                TextButton(
                  onPressed: () => _cerrarCon(const FiltrosDirectorio()),
                  child: const Text('Limpiar'),
                ),
            ],
          ),
          const NcSerpentina(width: 48),
          seccion('Ordenar por'),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final o in d.ordenes)
                ChoiceChip(
                  label: Text(o.texto),
                  selected: orden == o.valor,
                  showCheckmark: false,
                  onSelected: (_) => setState(() => _filtros =
                      _filtros.con(FiltrosDirectorio.orden, o.valor)),
                  selectedColor: widget.accent.fill,
                  backgroundColor: nc.itemFill,
                  side: BorderSide(
                      color: orden == o.valor ? widget.accent.fill : nc.border),
                  labelStyle: AppTypography.labelMedium(
                          color: orden == o.valor
                              ? widget.accent.onFill
                              : nc.textPrimary)
                      .copyWith(fontWeight: FontWeight.w600),
                ),
            ],
          ),
          for (final f in d.desplegables) ...[
            const SizedBox(height: 18),
            DropdownButtonFormField<String>(
              // Una opción que ya no existe en el servidor se muestra como «Todas» en vez de romper el panel
              initialValue: f.opciones.any((o) => o.valor == _filtros[f.clave])
                  ? _filtros[f.clave]
                  : '',
              isExpanded: true,
              decoration: InputDecoration(labelText: f.etiqueta),
              items: [
                DropdownMenuItem(value: '', child: Text(f.todos)),
                for (final o in f.opciones)
                  DropdownMenuItem(
                    value: o.valor,
                    child: Text(o.texto, overflow: TextOverflow.ellipsis),
                  ),
              ],
              onChanged: (v) =>
                  setState(() => _filtros = _filtros.con(f.clave, v)),
            ),
          ],
          const SizedBox(height: 10),
          Material(
            type: MaterialType.transparency,
            child: SwitchListTile(
              contentPadding: EdgeInsets.zero,
              value: _filtros[d.claveInterruptor] == 'true',
              onChanged: (v) => setState(() => _filtros =
                  _filtros.con(d.claveInterruptor, v ? 'true' : null)),
              title: Text(d.etiquetaInterruptor),
            ),
          ),
          const SizedBox(height: 20),
          NcPrimaryButton(
            label: 'Ver resultados',
            onPressed: () => _cerrarCon(_filtros),
          ),
        ],
      ),
    );
  }
}
