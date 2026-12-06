import 'package:flutter/material.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../core/theme/nc_theme.dart';
import '../nc_pressable.dart';

/// Diámetro del círculo de cada día.
const kDiaCirculo = 40.0;

class NcDayCell extends StatelessWidget {
  const NcDayCell({
    super.key,
    required this.label,
    this.muted = false,
    this.active = false,
    this.today = false,
    this.hasEvent = false,
    this.semantics,
    this.onTap,
  });

  final String label;
  final bool muted;
  final bool active;
  final bool today;
  final bool hasEvent;
  final String? semantics;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final nc = context.nc;
    final fg = active ? nc.onAzul : nc.textPrimary;
    // El círculo mide 40 en el centro de la celda (que sigue midiendo 48 o más para tocarla, RNF09): ocupando toda la
    // celda, el día elegido se veía como una mancha que se salía de la fila (5-dic)
    final cell = Opacity(
      opacity: muted ? 0.3 : 1,
      child: Center(
        child: SizedBox.square(
          dimension: kDiaCirculo,
          child: DecoratedBox(
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: active ? nc.azul : Colors.transparent,
              border: today && !active
                  ? Border.all(color: nc.azul.withValues(alpha: 0.6), width: 1.5)
                  : null,
              boxShadow: active && nc.isDark
                  ? [
                      BoxShadow(
                        color: AppColors.azulNeon.withValues(alpha: 0.35),
                        blurRadius: 10,
                      ),
                    ]
                  : null,
            ),
            child: Stack(
              alignment: Alignment.center,
              children: [
                Text(
                  label,
                  style: AppTypography.labelMedium(color: fg).copyWith(
                    fontSize: 15,
                    // Sin interlineado extra: la caja del número no toca el punto de los días con eventos
                    height: 1,
                    fontWeight: active || today ? FontWeight.w700 : FontWeight.w500,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
                if (hasEvent)
                  Positioned(
                    bottom: 3,
                    child: Container(
                      width: 5,
                      height: 5,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: active ? fg : nc.naranja,
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );

    // Un día de otro mes no se puede tocar: es un componente inactivo, se anuncia deshabilitado y su contraste no
    // cuenta (WCAG 1.4.3 exceptúa los componentes inactivos).
    if (onTap == null) {
      return muted
          ? Semantics(
              enabled: false,
              label: semantics,
              excludeSemantics: true,
              child: cell)
          : ExcludeSemantics(child: cell);
    }
    return Semantics(
      label: semantics,
      selected: active,
      button: true,
      onTap: onTap,
      excludeSemantics: true,
      child: NcPressable(onTap: onTap, pressedScale: 0.88, child: cell),
    );
  }
}
