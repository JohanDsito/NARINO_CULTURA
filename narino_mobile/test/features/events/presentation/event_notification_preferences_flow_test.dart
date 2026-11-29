import 'dart:async';
import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:narino_cultura/features/events/presentation/screens/event_notification_preferences_screen.dart';
import 'package:narino_cultura/features/notifications/data/notifications_service.dart';

import '../../../support/cobd_harness.dart';

/// Servicio de avisos controlado por el test.
class _Servicio extends NotificationsService {
  _Servicio({this.datos, this.errorAlLeer, this.errorAlGuardar});

  Map<String, dynamic>? datos;
  Object? errorAlLeer;
  Object? errorAlGuardar;

  /// Si no es null, leer y guardar esperan a que se complete.
  Future<void>? puerta;
  final List<Map<String, dynamic>> guardados = [];

  @override
  Future<Map<String, dynamic>> getEventPreferences() async {
    if (puerta != null) await puerta;
    if (errorAlLeer != null) throw errorAlLeer!;
    return datos ?? {};
  }

  @override
  Future<void> saveEventPreferences(Map<String, dynamic> data) async {
    if (puerta != null) await puerta;
    if (errorAlGuardar != null) throw errorAlGuardar!;
    guardados.add(data);
  }
}

DioException _http(int code) => DioException(
      requestOptions: RequestOptions(path: '/x'),
      response:
          Response(requestOptions: RequestOptions(path: '/x'), statusCode: code),
    );

void main() {
  setUp(() => FlutterSecureStorage.setMockInitialValues({}));

  Future<void> abrir(WidgetTester tester, _Servicio s) async {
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

  testWidgets('muestra lo que guardó el servidor: apagado, tipos y artistas',
      (tester) async {
    await abrir(
        tester,
        _Servicio(datos: {
          'all_enabled': false,
          'categories': {'concierto': false, 'inventado': true, 'taller': 3},
          'favorite_artists': ['Ana', 'Los Pastusos'],
        }));

    expect(find.text('No recibirás avisos de eventos'), findsOneWidget);
    expect(tester.widget<Switch>(find.byType(Switch)).value, isFalse);
    expect(find.text('Ana'), findsOneWidget);
    expect(find.text('Los Pastusos'), findsOneWidget);
  });

  testWidgets('si el servidor falla usa lo guardado en el teléfono',
      (tester) async {
    FlutterSecureStorage.setMockInitialValues({
      'event_notification_preferences': jsonEncode({
        'all_enabled': true,
        'categories': {'feria': false},
        'favorite_artists': ['Guardado'],
      }),
    });
    await abrir(tester, _Servicio(errorAlLeer: _http(500)));
    expect(find.text('Guardado'), findsOneWidget);
  });

  testWidgets('un caché dañado se ignora y se muestran los valores por defecto',
      (tester) async {
    FlutterSecureStorage.setMockInitialValues(
        {'event_notification_preferences': '{no es json'});
    await abrir(tester, _Servicio(errorAlLeer: _http(404)));
    expect(find.text('Aún no agregas artistas.'), findsOneWidget);
    expect(find.text('Te contamos cuando haya eventos que te gusten'),
        findsOneWidget);
  });

  testWidgets('apagar el interruptor cambia el texto', (tester) async {
    await abrir(tester, _Servicio(datos: {}));
    await tester.tap(find.byType(Switch));
    await tester.pumpAndSettle();
    expect(find.text('No recibirás avisos de eventos'), findsOneWidget);
  });

  testWidgets('agrega, repite, quita y limita artistas', (tester) async {
    await abrir(tester, _Servicio(datos: {}));
    final campo = find.byType(TextField);

    // Vacío no hace nada.
    await tester.tap(find.byTooltip('Agregar'));
    await tester.pump();
    expect(find.text('Aún no agregas artistas.'), findsOneWidget);

    await tester.enterText(campo, '  Ana  ');
    await tester.tap(find.byTooltip('Agregar'));
    await tester.pump();
    expect(find.widgetWithText(InputChip, 'Ana'), findsOneWidget);

    await tester.enterText(campo, 'ana');
    await tester.tap(find.byTooltip('Agregar'));
    await tester.pump();
    expect(find.text('Ya está en tu lista'), findsOneWidget);

    await tester.tap(find.byTooltip('Quitar Ana'));
    await tester.pump();
    expect(find.widgetWithText(InputChip, 'Ana'), findsNothing);

    for (var i = 0; i < 10; i++) {
      await tester.enterText(campo, 'Artista $i');
      await tester.testTextInput.receiveAction(TextInputAction.done);
      await tester.pump();
    }
    await tester.enterText(campo, 'Uno más');
    await tester.tap(find.byTooltip('Agregar'));
    await tester.pump();
    expect(find.text('Puedes seguir hasta 10 artistas aquí'), findsOneWidget);
  });

  testWidgets('guardar envía lo elegido, avisa y cierra', (tester) async {
    final s = _Servicio(datos: {
      'categories': {'feria': true},
      'favorite_artists': ['Ana'],
    });
    await abrir(tester, s);
    await tester.tap(find.text('Feria'));
    await tester.pump();
    await tester.tap(find.text('Guardar avisos'));
    await tester.pumpAndSettle();

    expect(s.guardados.single['all_enabled'], isTrue);
    expect((s.guardados.single['categories'] as Map)['feria'], isFalse);
    expect(s.guardados.single['favorite_artists'], ['Ana']);
    expect(find.text('Listo, guardamos tus avisos de eventos'),
        findsOneWidget);
    expect(find.text('Avisos de eventos'), findsNothing);
  });

  testWidgets('un error del servidor avisa y deja la pantalla abierta',
      (tester) async {
    await abrir(tester, _Servicio(datos: {}, errorAlGuardar: _http(500)));
    await tester.tap(find.text('Guardar avisos'));
    await tester.pumpAndSettle();

    expect(find.text('No pudimos guardar tus avisos. Intenta de nuevo.'),
        findsOneWidget);
    expect(find.text('Avisos de eventos'), findsOneWidget);
  });

  testWidgets('un error inesperado se guarda en el teléfono y cierra',
      (tester) async {
    await abrir(tester, _Servicio(datos: {}, errorAlGuardar: StateError('x')));
    await tester.tap(find.text('Guardar avisos'));
    await tester.pumpAndSettle();

    expect(find.text('Guardamos tus avisos en este teléfono'), findsOneWidget);
    expect(find.text('Avisos de eventos'), findsNothing);
  });

  testWidgets('405 también se trata como "sin endpoint"', (tester) async {
    await abrir(tester, _Servicio(datos: {}, errorAlGuardar: _http(405)));
    await tester.tap(find.text('Guardar avisos'));
    await tester.pumpAndSettle();
    expect(find.text('Guardamos tus avisos en este teléfono'), findsOneWidget);
  });

  testWidgets('si se sale mientras carga, no pasa nada', (tester) async {
    final puerta = Completer<void>();
    final servicio = _Servicio(datos: {'all_enabled': false})
      ..puerta = puerta.future;
    cobdPantalla(tester, alto: 1600);
    await tester.pumpWidget(cobdApp(
        EventNotificationPreferencesScreen(service: servicio)));
    await tester.pump();

    await tester.pumpWidget(const SizedBox());
    puerta.complete();
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
  });

  testWidgets('si se sale mientras guarda, no pasa nada', (tester) async {
    final servicio = _Servicio(datos: {});
    await abrir(tester, servicio);
    final puerta = Completer<void>();
    servicio.puerta = puerta.future;
    await tester.tap(find.text('Guardar avisos'));
    await tester.pump();

    await tester.pumpWidget(const SizedBox());
    puerta.complete();
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
  });
}
