import 'package:flutter/material.dart';

import '../../../../core/theme/app_typography.dart';
import '../../../../core/theme/nc_theme.dart';
import '../../../../core/utils/centavos.dart';
import '../../../../core/utils/glosario.dart';
import '../../../../shared/widgets/design/design.dart';
import '../../domain/grupo_cotizacion.dart';
import '../../domain/opcion_entrega.dart';

/// Lo que vende un artista y cómo puede entregarlo: envío por transportadora o recoger en persona, con su costo, o
/// por qué no está.
class EntregaDeArtista extends StatelessWidget {
  const EntregaDeArtista({
    super.key,
    required this.grupo,
    required this.elegida,
    required this.onChanged,
    this.habilitada = true,
  });

  final GrupoCotizacion grupo;

  /// El método elegido (o el único disponible).
  final String? elegida;
  final ValueChanged<String> onChanged;
  final bool habilitada;

  @override
  Widget build(BuildContext context) {
    final nc = context.nc;
    return NcCard(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(grupo.artista, style: AppTypography.labelSemiBold(color: nc.textPrimary)),
          const SizedBox(height: 4),
          Text(
            [
              grupo.obras.map((o) => o.titulo).join(', '),
              if (!grupo.dePrueba && grupo.diasDespacho != null) 'despacha en hasta ${grupo.diasDespacho} días hábiles',
            ].join(' · '),
            style: AppTypography.bodySmall(color: nc.textSecondary),
          ),
          // V-0037 (I): la obra de prueba del piloto no se entrega: ni plazo ni dónde recogerla
          if (grupo.dePrueba) ...[
            const SizedBox(height: 4),
            Text(TextosEntrega.obraDePrueba, style: AppTypography.bodySmall(color: nc.textSecondary)),
          ],
          const SizedBox(height: 8),
          // Las opciones pintan su toque en un Material propio: el fondo de la tarjeta lo taparía
          Material(
            type: MaterialType.transparency,
            child: RadioGroup<String>(
              groupValue: elegida,
              onChanged: (v) => onChanged(v!),
              child: Column(
                children: [
                  for (final o in grupo.opciones)
                    RadioListTile<String>(
                      contentPadding: EdgeInsets.zero,
                      value: o.metodo,
                      enabled: o.disponible && habilitada,
                      title: Text(TextosEntrega.metodo(o.metodo)),
                      subtitle: Text(_detalle(o)),
                    ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  static String _detalle(OpcionEntrega o) {
    if (!o.disponible) return o.motivo;
    final costo = o.costo == 0 ? TextosEntrega.gratis : copDe(o.costo!);
    return o.zona.isEmpty ? costo : '$costo · ${TextosEntrega.zona(o.zona)}';
  }
}
