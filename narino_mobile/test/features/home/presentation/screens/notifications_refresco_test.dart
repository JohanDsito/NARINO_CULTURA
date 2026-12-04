import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:narino_cultura/features/home/presentation/screens/home_screen/notifications_header_action.dart';
import 'package:narino_cultura/features/notifications/data/notifications_service.dart';
import 'package:narino_cultura/features/notifications/presentation/providers/notifications_provider.dart';

import '../../../../support/covb_app.dart';

/// Cada consulta del contador devuelve un número mayor, para ver cuántas hubo.
class _ServicioContador extends NotificationsService {
  int consultas = 0;

  @override
  Future<List<dynamic>> list({bool? onlyUnread}) async => const [];

  @override
  Future<int> unreadCount() async => ++consultas;
}

void main() {
  late _ServicioContador servicio;
  late int base;

  Future<void> abrir(WidgetTester tester) async {
    servicio = _ServicioContador();
    await tester.pumpWidget(covbApp(
      const Scaffold(body: NotificationsHeaderAction()),
      overrides: [notificationsServiceProvider.overrideWithValue(servicio)],
    ));
    for (var i = 0; i < 4; i++) {
      await tester.pump();
    }
    base = servicio.consultas;
  }

  testWidgets('pide el contador al abrir y lo muestra', (tester) async {
    await abrir(tester);
    expect(base, greaterThanOrEqualTo(1));
    expect(find.text('$base'), findsOneWidget);
  });

  testWidgets('lo vuelve a pedir cada 60 segundos mientras está abierta',
      (tester) async {
    await abrir(tester);

    await tester.pump(const Duration(seconds: 59));
    expect(servicio.consultas, base);

    await tester.pump(const Duration(seconds: 1));
    await tester.pump();
    expect(servicio.consultas, base + 1);
    await tester.pump();
    expect(find.text('${base + 1}'), findsOneWidget);

    await tester.pump(kRefrescoNoLeidas);
    await tester.pump();
    expect(servicio.consultas, base + 2);
  });

  testWidgets('en segundo plano no consulta y al volver pide una vez y retoma los 60 s',
      (tester) async {
    await abrir(tester);

    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    await tester.pump();
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
    await tester.pump();
    await tester.pump(const Duration(minutes: 5));
    expect(servicio.consultas, base);

    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.pump();
    await tester.pump();
    expect(servicio.consultas, base + 1);

    await tester.pump(const Duration(seconds: 59));
    expect(servicio.consultas, base + 1);
    await tester.pump(const Duration(seconds: 1));
    await tester.pump();
    expect(servicio.consultas, base + 2);
  });

  testWidgets('hidden también detiene el ciclo e inactive no lo toca',
      (tester) async {
    await abrir(tester);

    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.hidden);
    await tester.pump(const Duration(minutes: 5));
    expect(servicio.consultas, base);

    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.pump();
    await tester.pump();
    expect(servicio.consultas, base + 1);

    // Pasar a "inactive" (p. ej. una llamada) no detiene el ciclo.
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    await tester.pump(kRefrescoNoLeidas);
    await tester.pump();
    expect(servicio.consultas, base + 2);
  });

  testWidgets('al cerrar la pantalla deja de consultar', (tester) async {
    await abrir(tester);
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(minutes: 5));
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.pump();
    expect(servicio.consultas, base);
  });

  testWidgets('detached no detiene el ciclo; al volver a primer plano refresca',
      (tester) async {
    await abrir(tester);

    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.detached);
    await tester.pump(const Duration(minutes: 2));

    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.pump();
    await tester.pump();
    expect(servicio.consultas, greaterThan(base));
  });
}
