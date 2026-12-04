import 'package:flutter/material.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/nc_theme.dart';

/// Fondo "carnaval" (liviano para móvil): cuatro orbes de color difuminados y
/// quietos, en tomate, naranja, azul y magenta.
///
/// No tiene formas ni partículas que se muevan: Valery pidió quitarlas
/// (2026-11-30, «se ve raro»). Los orbes se pintan con degradados radiales en
/// vez de `blur` para no costar rendimiento.
class CarnavalBackground extends StatelessWidget {
  const CarnavalBackground({super.key});

  @override
  Widget build(BuildContext context) {
    final nc = context.nc;
    final orbOpacity = nc.isDark ? 0.45 : 0.28;

    return IgnorePointer(
      child: ExcludeSemantics(
        child: RepaintBoundary(
          child: LayoutBuilder(builder: (context, c) {
            // Igual que `inset: -60px`: el lienzo sobresale 60 px por lado.
            final w = c.maxWidth + 120;
            final h = c.maxHeight + 120;

            return OverflowBox(
              maxWidth: w,
              maxHeight: h,
              child: SizedBox(
                width: w,
                height: h,
                child: Stack(
                  clipBehavior: Clip.none,
                  children: [
                    _orb(
                        left: -40,
                        top: 0,
                        size: 280,
                        color: AppColors.tomate,
                        opacity: orbOpacity),
                    _orb(
                        right: -60,
                        top: h * 0.48,
                        size: 240,
                        color: AppColors.naranjaNeon,
                        opacity: orbOpacity),
                    _orb(
                        left: w * 0.10,
                        bottom: -60,
                        size: 320,
                        color: nc.azul,
                        opacity: nc.isDark ? 0.35 : orbOpacity),
                    _orb(
                        left: w * 0.35,
                        top: h * 0.28,
                        size: 220,
                        color: nc.magenta,
                        opacity: nc.isDark ? 0.25 : orbOpacity),
                  ],
                ),
              ),
            );
          }),
        ),
      ),
    );
  }

  Widget _orb({
    double? left,
    double? right,
    double? top,
    double? bottom,
    required double size,
    required Color color,
    required double opacity,
  }) {
    // El desenfoque de 56 px de la web se imita con un degradado radial que
    // se extiende 56 px más allá del círculo.
    const spread = 56.0;
    final total = size + spread * 2;
    return Positioned(
      left: left == null ? null : left - spread,
      right: right == null ? null : right - spread,
      top: top == null ? null : top - spread,
      bottom: bottom == null ? null : bottom - spread,
      child: Container(
        width: total,
        height: total,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          gradient: RadialGradient(
            colors: [
              color.withValues(alpha: opacity),
              color.withValues(alpha: opacity * 0.75),
              color.withValues(alpha: 0),
            ],
            stops: const [0, 0.42, 1],
          ),
        ),
      ),
    );
  }
}
