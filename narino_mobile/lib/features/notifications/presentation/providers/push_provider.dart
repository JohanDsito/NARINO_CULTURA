import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/push/mensajeria.dart';
import '../../../../core/push/mensajeria_firebase.dart';
import 'notifications_provider.dart';
import 'push_controller.dart';

final mensajeriaProvider = Provider<Mensajeria>((ref) => MensajeriaFirebase());

final pushControllerProvider = Provider<PushController>((ref) {
  final controller = PushController(ref.read(mensajeriaProvider), ref.read(notificationsServiceProvider));
  ref.onDispose(controller.dispose);
  return controller;
});
