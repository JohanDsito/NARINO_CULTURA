import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:mocktail/mocktail.dart';
import 'package:narino_cultura/features/notifications/data/notifications_service.dart';
import 'package:narino_cultura/features/notifications/presentation/providers/notifications_provider.dart';
import 'package:narino_cultura/features/notifications/presentation/screens/notifications_screen.dart';
import 'package:narino_cultura/features/notifications/presentation/screens/notifications_screen/notification_tile.dart';

import '../../../../support/profile_pump.dart';
import '../../../../support/pautas_accesibilidad.dart';

class _MockService extends Mock implements NotificationsService {}

Map<String, dynamic> _n(
  String id, {
  bool read = false,
  String type = 'AUCTION_BID',
  Duration ago = Duration.zero,
  Map<String, dynamic> data = const {},
}) =>
    {
      'id': id,
      'title': 'Titulo $id',
      'body': 'Cuerpo $id',
      'type': type,
      'read': read,
      'data': data,
      'created_at':
          DateTime.now().subtract(ago).toUtc().toIso8601String(),
    };

void main() {
  late _MockService service;

  setUp(() {
    service = _MockService();
    when(() => service.markRead(any())).thenAnswer((_) async {});
    when(() => service.readAll()).thenAnswer((_) async {});
    when(() => service.unreadCount()).thenAnswer((_) async => 0);
  });

  Future<void> pump(WidgetTester tester) => pumpProfileRouted(
        tester,
        const NotificationsScreen(),
        overrides: [notificationsServiceProvider.overrideWithValue(service)],
      ).then((_) => tester.pumpAndSettle());

  testWidgets('muestra un indicador mientras carga', (tester) async {
    when(() => service.list()).thenAnswer((_) async {
      await Future<void>.delayed(const Duration(seconds: 1));
      return [];
    });

    await pumpProfileRouted(tester, const NotificationsScreen(), overrides: [
      notificationsServiceProvider.overrideWithValue(service),
    ]);

    expect(find.byType(CircularProgressIndicator), findsOneWidget);
    await tester.pump(const Duration(seconds: 2));
  });

  // Visto en el celular: al cerrar sesión la bandeja se pedía sin sesión y la siguiente persona veía «Tu sesión
  // expiró» al abrir sus avisos. Ahora cada vez que se abre la pantalla la bandeja se pide de nuevo.
  testWidgets('cada vez que se abre vuelve a pedir la bandeja: no se queda con un error de antes', (tester) async {
    var intentos = 0;
    when(() => service.list()).thenAnswer((_) async {
      if (++intentos == 1) throw 'Tu sesión expiró. Inicia sesión nuevamente.';
      return [_n('1')];
    });
    final router = await pumpProfileRouted(
      tester,
      const Scaffold(body: Text('INICIO')),
      overrides: [notificationsServiceProvider.overrideWithValue(service)],
      extraRoutes: [GoRoute(path: '/avisos', builder: (_, __) => const NotificationsScreen())],
    );
    router.push('/avisos');
    await tester.pumpAndSettle();
    expect(find.textContaining('Tu sesión expiró'), findsOneWidget);

    router.pop();
    await tester.pumpAndSettle();
    router.push('/avisos');
    await tester.pumpAndSettle();
    expect(find.text('Titulo 1'), findsOneWidget);
    expect(find.textContaining('Tu sesión expiró'), findsNothing);
  });

  testWidgets('vacío: muestra "Estás al día"', (tester) async {
    when(() => service.list()).thenAnswer((_) async => []);

    await pump(tester);

    expect(find.text('Estás al día'), findsOneWidget);
    expect(find.byTooltip('Marcar todas como leídas'), findsNothing);
  });

  testWidgets('error: muestra el mensaje y reintenta al pulsar', (tester) async {
    var intentos = 0;
    when(() => service.list()).thenAnswer((_) async {
      intentos++;
      if (intentos == 1) {
        throw DioException(
          requestOptions: RequestOptions(path: '/n'),
          type: DioExceptionType.connectionError,
        );
      }
      return [_n('1')];
    });

    await pump(tester);

    expect(find.text('No pudimos cargar tus notificaciones'), findsOneWidget);
    expect(find.text('No se pudo conectar al servidor.'), findsOneWidget);

    await tester.tap(find.text('Reintentar'));
    await tester.pumpAndSettle();

    expect(find.text('Titulo 1'), findsOneWidget);
    expect(intentos, 2);
  });

  testWidgets('agrupa por Hoy / Esta semana / Antes y cuenta sin leer',
      (tester) async {
    when(() => service.list()).thenAnswer((_) async => [
          _n('1'),
          _n('2', ago: const Duration(days: 3), read: true),
          _n('3', ago: const Duration(days: 30), read: true),
        ]);

    await pump(tester);

    expect(find.text('HOY'), findsOneWidget);
    expect(find.text('ESTA SEMANA'), findsOneWidget);
    expect(find.text('ANTES'), findsOneWidget);
    expect(find.text('Sin leer · 1'), findsOneWidget);
    expect(find.byType(NotificationTile), findsNWidgets(3));
  });

  testWidgets('el filtro "Sin leer" oculta las leídas y vuelve a "Todas"',
      (tester) async {
    when(() => service.list()).thenAnswer((_) async => [
          _n('1'),
          _n('2', read: true),
        ]);

    await pump(tester);
    await tester.tap(find.text('Sin leer · 1'));
    await tester.pumpAndSettle();

    expect(find.text('Titulo 1'), findsOneWidget);
    expect(find.text('Titulo 2'), findsNothing);

    await tester.tap(find.text('Todas'));
    await tester.pumpAndSettle();

    expect(find.text('Titulo 2'), findsOneWidget);
  });

  testWidgets('filtro "Sin leer" con todo leído muestra "Ya leíste todo"',
      (tester) async {
    when(() => service.list())
        .thenAnswer((_) async => [_n('1', read: true)]);

    await pump(tester);
    await tester.tap(find.text('Sin leer'));
    await tester.pumpAndSettle();

    expect(find.text('Ya leíste todo'), findsOneWidget);
  });

  testWidgets('"Marcar todas como leídas" llama al servidor y oculta el botón',
      (tester) async {
    when(() => service.list()).thenAnswer((_) async => [_n('1'), _n('2')]);

    await pump(tester);
    await tester.tap(find.byTooltip('Marcar todas como leídas'));
    await tester.pumpAndSettle();

    verify(() => service.readAll()).called(1);
    expect(find.byTooltip('Marcar todas como leídas'), findsNothing);
  });

  testWidgets('tocar una notificación la marca leída y navega a su ruta',
      (tester) async {
    when(() => service.list()).thenAnswer((_) async => [
          _n('1', data: {'auction_id': 'a7'}),
        ]);

    await pump(tester);
    await tester.tap(find.text('Titulo 1'));
    await tester.pumpAndSettle();

    verify(() => service.markRead('1')).called(1);
    expect(find.text('RUTA /auctions/a7'), findsOneWidget);
  });

  testWidgets('tocar una notificación sin ruta solo la marca como leída',
      (tester) async {
    when(() => service.list()).thenAnswer((_) async => [_n('1')]);

    await pump(tester);
    await tester.tap(find.text('Titulo 1'));
    await tester.pumpAndSettle();

    verify(() => service.markRead('1')).called(1);
    expect(find.textContaining('RUTA'), findsNothing);
  });

  // RNF09 (a): con avisos leídos y sin leer
  testWidgets('cumple las pautas de accesibilidad en claro y oscuro', (tester) async {
    when(() => service.list()).thenAnswer((_) async => [
          _n('1'),
          _n('2', read: true, type: 'ORDER_PAID', ago: const Duration(hours: 3)),
        ]);
    await expectPautasAccesibilidad(tester, (tema) async {
      await pumpProfileRouted(tester, NotificationsScreen(key: UniqueKey()),
          theme: tema,
          overrides: [notificationsServiceProvider.overrideWithValue(service)]);
      await tester.pumpAndSettle();
    });
  });
}
