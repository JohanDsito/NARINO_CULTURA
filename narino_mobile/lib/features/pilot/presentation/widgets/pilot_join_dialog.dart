import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../providers/pilot_provider.dart';

/// Desde el login: el participante escribe el código de ingreso que le dicta quien lo acompaña (si el QR no funciona).
/// Si todavía no firmó el consentimiento, lo lleva a firmarlo.
class PilotJoinDialog extends ConsumerStatefulWidget {
  const PilotJoinDialog({super.key});

  static Future<void> abrir(BuildContext context) =>
      showDialog<void>(context: context, builder: (_) => const PilotJoinDialog());

  @override
  ConsumerState<PilotJoinDialog> createState() => _PilotJoinDialogState();
}

class _PilotJoinDialogState extends ConsumerState<PilotJoinDialog> {
  final _codigo = TextEditingController();

  @override
  void dispose() {
    _codigo.dispose();
    super.dispose();
  }

  Future<void> _entrar() async {
    if (_codigo.text.trim().isEmpty) return;
    final dentro = await ref.read(pilotControllerProvider.notifier).unirse(_codigo.text);
    if (!dentro || !mounted) return;
    Navigator.of(context).pop();
    if (ref.read(pilotControllerProvider).sesion?.consentida == false) {
      ref.read(pilotNavegarProvider)('/piloto/consentimiento');
    }
  }

  @override
  Widget build(BuildContext context) {
    final estado = ref.watch(pilotControllerProvider);
    return AlertDialog(
      title: const Text('Prueba piloto'),
      content: TextField(
        controller: _codigo,
        autofocus: true,
        textCapitalization: TextCapitalization.characters,
        maxLength: 6,
        decoration: InputDecoration(
          labelText: 'Código de la prueba',
          helperText: 'Te lo da quien te acompaña.',
          errorText: estado.error,
        ),
        onSubmitted: (_) => _entrar(),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.of(context).pop(), child: const Text('Cancelar')),
        FilledButton(onPressed: estado.ocupado ? null : _entrar, child: const Text('Entrar')),
      ],
    );
  }
}
