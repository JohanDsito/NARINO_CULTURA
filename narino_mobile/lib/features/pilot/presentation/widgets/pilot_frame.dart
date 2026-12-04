import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../providers/pilot_provider.dart';
import 'pilot_banner.dart';

/// Pone la franja de la prueba piloto encima de todas las pantallas mientras el celular está en el modo piloto.
class PilotFrame extends ConsumerWidget {
  const PilotFrame({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final activo = ref.watch(pilotControllerProvider.select((s) => s.activo));
    // La misma estructura con o sin franja, y la pantalla con llave: al entrar o salir del modo piloto el navegador
    // no se vuelve a crear y la pantalla abierta conserva lo escrito y su lugar
    return Column(
      children: [
        if (activo) const PilotBanner(),
        Expanded(
          key: const ValueKey('pantalla'),
          // La franja ya ocupa la barra de estado: las pantallas no vuelven a dejar ese espacio
          child: MediaQuery.removePadding(context: context, removeTop: activo, child: child),
        ),
      ],
    );
  }
}
