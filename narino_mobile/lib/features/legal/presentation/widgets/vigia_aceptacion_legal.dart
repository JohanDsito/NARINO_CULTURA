import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/utils/storage_utils.dart';
import '../../../auth/domain/auth_state.dart';
import '../../../auth/presentation/providers/auth_provider.dart';
import '../../data/aviso_por_aceptar.dart';
import '../providers/legal_providers.dart';

/// V-0037 (G): abre «Actualizamos los términos y la política» al entrar (o al abrir la app con la sesión iniciada) si
/// la cuenta no tiene aceptadas las versiones vigentes, salvo que ya dijo «Ahora no» en esta visita; y siempre que una
/// acción responde `legal_pending`.
class VigiaAceptacionLegal extends ConsumerStatefulWidget {
  const VigiaAceptacionLegal({super.key, required this.child});

  final Widget child;

  @override
  ConsumerState<VigiaAceptacionLegal> createState() => _VigiaAceptacionLegalState();
}

class _VigiaAceptacionLegalState extends ConsumerState<VigiaAceptacionLegal> {
  @override
  void initState() {
    super.initState();
    avisoPorAceptar.addListener(_abrir);
    _alAbrirLaApp();
  }

  @override
  void dispose() {
    avisoPorAceptar.removeListener(_abrir);
    super.dispose();
  }

  void _abrir() => ref.read(abrirAceptacionLegalProvider)();

  Future<void> _alAbrirLaApp() async {
    if (await StorageUtils.hasToken() && mounted) await _revisar();
  }

  Future<void> _revisar() async {
    if (ref.read(aplazamientoLegalProvider)) return;
    final bool pendiente;
    try {
      pendiente = await ref.read(legalServiceProvider).pendiente();
    } catch (_) {
      // Sin red o sin sesión no se sabe: la pantalla se abrirá cuando una acción la necesite
      return;
    }
    if (pendiente && mounted && !ref.read(aplazamientoLegalProvider)) _abrir();
  }

  @override
  Widget build(BuildContext context) {
    // Cada vez que se entra es una visita nueva: «Ahora no» de la anterior ya no cuenta
    ref.listen<bool>(authProvider.select((s) => s.status == AuthStatus.authenticated), (antes, ahora) {
      if (!ahora || antes == true) return;
      ref.read(aplazamientoLegalProvider.notifier).reanudar();
      _revisar();
    });
    return widget.child;
  }
}
