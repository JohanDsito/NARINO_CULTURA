import 'package:flutter/material.dart';
import '../../../core/theme/nc_theme.dart';
import 'carnaval_background.dart';

/// El fondo de las pantallas con pestañas: el color de fondo del tema con los orbes del carnaval detrás de [child].
///
/// Lo usa `MainShell`, y las pruebas de una pantalla de pestaña la montan sobre él para verla como la ve la persona
/// (las pantallas de pestaña son transparentes).
class NcFondoCarnaval extends StatelessWidget {
  const NcFondoCarnaval({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return ColoredBox(
      color: context.nc.bg,
      child: Stack(
        children: [
          const Positioned.fill(child: CarnavalBackground()),
          child,
        ],
      ),
    );
  }
}
