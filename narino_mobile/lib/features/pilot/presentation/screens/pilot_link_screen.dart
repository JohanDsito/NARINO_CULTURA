import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/theme/nc_theme.dart';
import '../../../../shared/widgets/design/design.dart';
import '../providers/pilot_provider.dart';
import '../widgets/pilot_join_dialog.dart';

/// `/piloto/<token>`: el QR o el enlace del observador abre aquí la app (App Link, #515). Sirve una sola vez: deja el
/// celular en el modo piloto y lleva al consentimiento. Si ya se usó o venció, ofrece el código de respaldo.
class PilotLinkScreen extends ConsumerStatefulWidget {
  const PilotLinkScreen({super.key, required this.token});

  final String token;

  @override
  ConsumerState<PilotLinkScreen> createState() => _PilotLinkScreenState();
}

class _PilotLinkScreenState extends ConsumerState<PilotLinkScreen> {
  bool _fallo = false;

  @override
  void initState() {
    super.initState();
    // Una sola vez por pantalla: el enlace no se puede volver a usar
    Future.microtask(_entrar);
  }

  Future<void> _entrar() async {
    final control = ref.read(pilotControllerProvider.notifier);
    final dentro = await control.canjear(widget.token);
    if (!mounted) return;
    if (!dentro) return setState(() => _fallo = true);
    final firmada = ref.read(pilotControllerProvider).sesion!.consentida;
    context.go(firmada ? '/login' : '/piloto/consentimiento');
  }

  @override
  Widget build(BuildContext context) {
    final error = ref.watch(pilotControllerProvider.select((s) => s.error));
    final texto = Theme.of(context).textTheme;
    return Scaffold(
      appBar: AppBar(title: const Text('Prueba piloto')),
      body: ListView(
        padding: const EdgeInsets.all(20),
        children: _fallo
            ? [
                Text(error!, style: texto.bodyMedium?.copyWith(color: context.nc.error)),
                const SizedBox(height: 16),
                NcPrimaryButton(label: 'Vengo a la prueba piloto', onPressed: () => PilotJoinDialog.abrir(context)),
                const SizedBox(height: 8),
                NcSecondaryButton(label: 'Ir al inicio de sesión', onPressed: () => context.go('/login')),
              ]
            : [Text('Entrando a la prueba…', style: texto.bodyMedium)],
      ),
    );
  }
}
