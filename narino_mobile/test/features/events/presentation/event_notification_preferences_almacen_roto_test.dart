import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:narino_cultura/features/events/presentation/screens/event_notification_preferences_screen.dart';
import 'package:narino_cultura/features/notifications/data/notifications_service.dart';

import '../../../support/cobd_almacen_roto.dart';
import '../../../support/cobd_harness.dart';

class _Servicio extends NotificationsService {
  _Servicio(this.datos);

  final Map<String, dynamic> datos;
  final guardados = <Map<String, dynamic>>[];

  @override
  Future<Map<String, dynamic>> getEventPreferences() async => datos;

  @override
  Future<void> saveEventPreferences(Map<String, dynamic> data) async =>
      guardados.add(data);
}

// Este archivo no usa setMockInitialValues: el llavero responde con error.
void main() {
  Future<void> abrir(WidgetTester tester, _Servicio s) async {
    cobdRomperAlmacen();
    cobdPantalla(tester, alto: 1600);
    await tester.pumpWidget(cobdApp(
      Builder(
        builder: (c) => Scaffold(
          body: TextButton(
              onPressed: () => c.push('/prefs'), child: const Text('abrir')),
        ),
      ),
      rutas: [
        GoRoute(
            path: '/prefs',
            builder: (_, __) => EventNotificationPreferencesScreen(service: s)),
      ],
    ));
    await tester.tap(find.text('abrir'));
    await tester.pumpAndSettle();
  }

  testWidgets('si el llavero falla, igual muestra lo que dice el servidor',
      (tester) async {
    await abrir(
        tester,
        _Servicio({
          'all_enabled': true,
          'favorite_artists': ['Ana'],
        }));
    expect(find.text('Ana'), findsOneWidget);
  });

  testWidgets('si el llavero falla al guardar, igual guarda y cierra',
      (tester) async {
    final servicio = _Servicio({});
    await abrir(tester, servicio);

    await tester.tap(find.text('Guardar avisos'));
    await tester.pumpAndSettle();

    expect(servicio.guardados, hasLength(1));
    expect(find.text('Listo, guardamos tus avisos de eventos'),
        findsOneWidget);
  });
}
