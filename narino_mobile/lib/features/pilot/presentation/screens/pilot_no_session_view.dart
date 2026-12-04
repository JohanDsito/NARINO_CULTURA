import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../../shared/widgets/design/design.dart';

/// Las pantallas del participante fuera del modo piloto: no tienen nada que mostrar.
class PilotNoSessionView extends StatelessWidget {
  const PilotNoSessionView({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Prueba piloto')),
      body: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          Text(
            'Esta pantalla es de la prueba piloto. Entra con el QR o con el código que te da quien te acompaña.',
            style: Theme.of(context).textTheme.bodyMedium,
          ),
          const SizedBox(height: 16),
          NcSecondaryButton(label: 'Ir al inicio de sesión', onPressed: () => context.go('/login')),
        ],
      ),
    );
  }
}
