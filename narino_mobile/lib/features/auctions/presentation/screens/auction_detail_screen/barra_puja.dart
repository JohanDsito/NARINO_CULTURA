import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../../../../core/theme/app_typography.dart';
import '../../../../../core/theme/nc_theme.dart';
import '../../../../../core/utils/glosario.dart';
import '../../../../../shared/widgets/design/design.dart';
import '../../widgets/subasta_ui.dart';

/// Barra fija para pujar con montos sugeridos (+5 %, +10 %, +20 %, nunca por
/// debajo de la puja mínima), con la regla de pago a la vista (#508).
class BarraPuja extends StatelessWidget {
  const BarraPuja({
    super.key,
    required this.controller,
    required this.precioActual,
    required this.pujaMinima,
    required this.loading,
    required this.bloqueada,
    required this.onPujar,
  });

  final TextEditingController controller;
  final double precioActual;

  /// La puja más baja que se acepta ahora (HU-27).
  final double pujaMinima;
  final bool loading;

  /// Pujas bloqueadas por dos subastas ganadas sin pagar: avisa y no deja escribir ni pujar.
  final bool bloqueada;
  final VoidCallback onPujar;

  @override
  Widget build(BuildContext context) {
    final nc = context.nc;
    double redondear(double v) => (v / 1000).ceil() * 1000;
    final sugeridos = [1.05, 1.10, 1.20]
        .map((f) => redondear(precioActual * f))
        .map((s) => s < pujaMinima ? redondear(pujaMinima) : s)
        .toSet()
        .toList();

    return NcGlassBottomBar(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(Glosario.reglaDePago,
                  textAlign: TextAlign.center,
                  style: AppTypography.bodySmall(color: nc.textSecondary)),
              const SizedBox(height: 8),
              if (bloqueada) ...[
                Semantics(
                  liveRegion: true,
                  child: Container(
                    width: double.infinity,
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                    decoration: BoxDecoration(
                      color: nc.tomateA.tint,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: nc.tomateA.fill.withValues(alpha: 0.45)),
                    ),
                    child: Text(Glosario.pujasBloqueadas,
                        style: AppTypography.labelMedium(color: nc.tomateA.ink)),
                  ),
                ),
                const SizedBox(height: 10),
              ],
              Row(
                children: [
                  for (final s in sugeridos) ...[
                    Expanded(
                      child: NcPressable(
                        onTap: bloqueada ? null : () => controller.text = s.toStringAsFixed(0),
                        semanticLabel: 'Pujar ${formatCOP(s)}',
                        // RNF09: al menos 48 de alto, y TalkBack lee «Pujar $X» una sola vez
                        child: ExcludeSemantics(
                          child: Container(
                            constraints: const BoxConstraints(minHeight: 48),
                            padding: const EdgeInsets.symmetric(vertical: 9),
                            alignment: Alignment.center,
                            decoration: BoxDecoration(
                              color: nc.subastas.tint,
                              borderRadius: BorderRadius.circular(99),
                              border: Border.all(
                                  color: nc.subastas.fill
                                      .withValues(alpha: 0.45)),
                            ),
                            child: Text(formatCOP(s),
                                style: AppTypography.labelMedium(
                                        color: nc.subastas.ink)
                                    .copyWith(fontWeight: FontWeight.w700)),
                          ),
                        ),
                      ),
                    ),
                    if (s != sugeridos.last) const SizedBox(width: 8),
                  ],
                ],
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: controller,
                      keyboardType: TextInputType.number,
                      inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                      enabled: !loading && !bloqueada,
                      onSubmitted: (_) => onPujar(),
                      decoration: InputDecoration(
                        hintText: 'Mínimo ${formatCOP(pujaMinima)}',
                        prefixText: r'$ ',
                        isDense: true,
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(99),
                        ),
                        enabledBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(99),
                          borderSide: BorderSide(color: nc.border),
                        ),
                        focusedBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(99),
                          borderSide:
                              BorderSide(color: nc.subastas.fill, width: 1.5),
                        ),
                        contentPadding: const EdgeInsets.symmetric(
                            horizontal: 18, vertical: 14),
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  NcPrimaryButton(
                    label: 'Pujar',
                    icon: Icons.gavel_rounded,
                    expand: false,
                    loading: loading,
                    onPressed: bloqueada ? null : onPujar,
                  ),
                ],
              ),
            ],
          ),
    );
  }
}
