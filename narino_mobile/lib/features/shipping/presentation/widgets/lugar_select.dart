import 'package:flutter/material.dart';

import '../../domain/divipola_model.dart';
import '../../domain/municipio.dart';

/// Departamento y municipio del DANE, como en la web: primero el departamento (Nariño, si no hay otro) y después el
/// municipio de ese departamento. [onChanged] recibe el código del municipio, o '' al cambiar de departamento.
class LugarSelect extends StatefulWidget {
  const LugarSelect({
    super.key,
    required this.divipola,
    required this.municipio,
    required this.onChanged,
    this.etiqueta = 'Municipio',
    this.autovalidateMode,
  });

  final DivipolaModel divipola;
  final String municipio;
  final ValueChanged<String> onChanged;
  final String etiqueta;
  final AutovalidateMode? autovalidateMode;

  @override
  State<LugarSelect> createState() => _LugarSelectState();
}

class _LugarSelectState extends State<LugarSelect> {
  late String _departamento =
      widget.divipola.departamentoDe(widget.municipio)?.codigo ?? DivipolaModel.narino;

  @override
  Widget build(BuildContext context) {
    final departamentos = widget.divipola.departamentos;
    final actual = departamentos.where((d) => d.codigo == _departamento).firstOrNull;
    final municipios = actual?.municipios ?? const <Municipio>[];
    final municipio = municipios.any((m) => m.codigo == widget.municipio) ? widget.municipio : null;
    return Column(
      children: [
        DropdownButtonFormField<String>(
          initialValue: actual?.codigo,
          isExpanded: true,
          decoration: const InputDecoration(labelText: 'Departamento'),
          items: [for (final d in departamentos) DropdownMenuItem(value: d.codigo, child: Text(d.nombre))],
          onChanged: (v) {
            setState(() => _departamento = v!);
            widget.onChanged('');
          },
        ),
        const SizedBox(height: 12),
        // Con llave: al cambiar de departamento, la lista de municipios empieza sin elegir
        DropdownButtonFormField<String>(
          key: ValueKey('municipios-$_departamento'),
          initialValue: municipio,
          isExpanded: true,
          autovalidateMode: widget.autovalidateMode,
          decoration: InputDecoration(labelText: widget.etiqueta),
          items: [for (final m in municipios) DropdownMenuItem(value: m.codigo, child: Text(m.nombre))],
          validator: (v) => v == null ? 'Elige un municipio de la lista.' : null,
          onChanged: (v) => widget.onChanged(v!),
        ),
      ],
    );
  }
}
