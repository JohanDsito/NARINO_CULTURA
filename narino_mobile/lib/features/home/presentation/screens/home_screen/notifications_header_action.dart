import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../../shared/widgets/design/design.dart';
import '../../../../notifications/presentation/providers/notifications_provider.dart';

/// Cada cuánto se vuelve a pedir el contador de no leídas (igual que en la web).
const kRefrescoNoLeidas = Duration(seconds: 60);

/// Campana con el contador de avisos sin leer. El contador se actualiza al
/// abrir la pantalla, cada 60 s mientras está abierta y al volver la app a
/// primer plano.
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
    if (state == AppLifecycleState.resumed) _refrescar();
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
