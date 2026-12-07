import 'package:flutter/material.dart';

import '../../../../../core/theme/app_typography.dart';
import '../../../../../core/theme/nc_theme.dart';
import '../../../domain/filtro_compras.dart';
import '../../widgets/tienda_ui/order_card.dart' show fechaCorta;

/// HU-24: el rango de fechas de «Mis compras». Abre el selector de rango y deja quitarlo.
class FechasDeCompra extends StatelessWidget {
  const FechasDeCompra({super.key, required this.filtro, required this.onCambio, this.hoy});

  final FiltroCompras filtro;
  final void Function(DateTime? desde, DateTime? hasta) onCambio;

  /// El día de hoy (por defecto, el del reloj). Las pruebas pasan uno fijo.
  final DateTime? hoy;

  String get _texto {
    final (desde, hasta) = (filtro.desde, filtro.hasta);
    if (desde == null && hasta == null) return 'Todas las fechas';
    if (desde == null) return 'Hasta el ${fechaCorta(hasta!)}';
    if (hasta == null) return 'Desde el ${fechaCorta(desde)}';
    return '${fechaCorta(desde)} – ${fechaCorta(hasta)}';
  }

  Future<void> _elegir(BuildContext context) async {
    final ahora = hoy ?? DateTime.now();
    final ultimo = DateTime(ahora.year, ahora.month, ahora.day);
    final rango = await showDateRangePicker(
      context: context,
      firstDate: DateTime(2025),
      lastDate: ultimo,
      initialDateRange: filtro.desde != null && filtro.hasta != null
          ? DateTimeRange(start: filtro.desde!, end: filtro.hasta!)
          : null,
      helpText: 'Fechas de compra',
      saveText: 'Aplicar',
    );
    if (rango != null) onCambio(rango.start, rango.end);
  }

  @override
  Widget build(BuildContext context) {
    final nc = context.nc;
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 4, 8, 0),
      child: Row(
        children: [
          Expanded(
            child: TextButton.icon(
              style: TextButton.styleFrom(alignment: Alignment.centerLeft, minimumSize: const Size(48, 48)),
              onPressed: () => _elegir(context),
              icon: Icon(Icons.date_range_rounded, color: nc.tienda.fill),
              label: Text(_texto, style: AppTypography.labelMedium(color: nc.textPrimary)),
            ),
          ),
          if (filtro.tieneFechas)
            IconButton(
              tooltip: 'Quitar las fechas',
              icon: Icon(Icons.close_rounded, color: nc.textSecondary),
              onPressed: () => onCambio(null, null),
            ),
        ],
      ),
    );
  }
}
