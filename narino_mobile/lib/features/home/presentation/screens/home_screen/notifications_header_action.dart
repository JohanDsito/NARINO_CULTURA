import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../../shared/widgets/design/design.dart';
import '../../../../notifications/presentation/providers/notifications_provider.dart';

/// Cada cuánto se vuelve a pedir el contador de no leídas (igual que en la web).
const kRefrescoNoLeidas = Duration(seconds: 60);

/// Campana con el contador de avisos sin leer. El contador se actualiza al
/// abrir la pantalla, cada 60 s mientras la app está en primer plano y al
/// volver a ella. Con la app en segundo plano no consulta.
class NotificationsHeaderAction extends ConsumerStatefulWidget {
  const NotificationsHeaderAction({super.key});

  @override
  ConsumerState<NotificationsHeaderAction> createState() =>
      _NotificationsHeaderActionState();
}

class _NotificationsHeaderActionState
    extends ConsumerState<NotificationsHeaderAction>
    with WidgetsBindingObserver {
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _iniciarCiclo();
  }

  void _iniciarCiclo() {
    _timer?.cancel();
    _timer = Timer.periodic(kRefrescoNoLeidas, (_) => _refrescar());
  }

  @override
  void dispose() {
    _timer?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    switch (state) {
      case AppLifecycleState.paused:
      case AppLifecycleState.hidden:
        _timer?.cancel();
        _timer = null;
      case AppLifecycleState.resumed:
        _refrescar();
        _iniciarCiclo();
      case AppLifecycleState.inactive:
      case AppLifecycleState.detached:
        break;
    }
  }

  void _refrescar() => ref.invalidate(unreadNotificationsCountProvider);

  @override
  Widget build(BuildContext context) {
    final unread = ref.watch(unreadNotificationsCountProvider).valueOrNull ?? 0;
    return NcIconButton(
      icon: Icons.notifications_none_rounded,
      tooltip: 'Notificaciones',
      badge: unread,
      onPressed: () => context.push('/notifications'),
    );
  }
}
