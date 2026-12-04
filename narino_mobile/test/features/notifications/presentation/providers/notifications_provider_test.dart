import 'dart:async';

import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:narino_cultura/features/notifications/data/notifications_service.dart';
import 'package:narino_cultura/features/notifications/presentation/providers/notifications_provider.dart';

class _MockService extends Mock implements NotificationsService {}

Map<String, dynamic> _n(String id, {bool read = false}) =>
    {'id': id, 'title': 'N$id', 'read': read, 'type': 'EVENT_X'};

DioException _dio(DioExceptionType type, {int? status, Object? data}) {
  final o = RequestOptions(path: '/n');
  return DioException(
    requestOptions: o,
    type: type,
    response: status == null
        ? null
        : Response(requestOptions: o, statusCode: status, data: data),
  );
}

void main() {
  late _MockService service;

  ProviderContainer build() {
    final c = ProviderContainer(
      overrides: [notificationsServiceProvider.overrideWithValue(service)],
    );
    addTearDown(c.dispose);
    return c;
  }

  Future<NotificationsNotifier> loaded(ProviderContainer c) async {
    c.listen(notificationsProvider, (_, __) {});
    final n = c.read(notificationsProvider.notifier);
    await n.load();
    return n;
  }

  setUp(() => service = _MockService());

  test('el proveedor del servicio crea un NotificationsService real', () {
    final c = ProviderContainer();
    addTearDown(c.dispose);
    expect(c.read(notificationsServiceProvider), isA<NotificationsService>());
  });

  group('load', () {
    test('crearlo no pide nada: tras cerrar sesión no queda un error de una carga sin sesión', () async {
      final c = build();
      c.listen(notificationsProvider, (_, __) {});
      await pumpEventQueue();
      expect(c.read(notificationsProvider).isLoading, isTrue);
      verifyNever(() => service.list());
    });

    test('arranca en carga y luego publica las notificaciones', () async {
      when(() => service.list()).thenAnswer((_) async => [_n('1'), _n('2'), 7]);
      final c = build();
      c.listen(notificationsProvider, (_, __) {});

      expect(c.read(notificationsProvider).isLoading, isTrue);
      await c.read(notificationsProvider.notifier).load();

      final items = c.read(notificationsProvider).value!;
      expect(items.map((e) => e.id), ['1', '2']);
    });

    final casos = <String, (DioException, String)>{
      'timeout de conexión': (
        _dio(DioExceptionType.connectionTimeout),
        'No se pudo conectar al servidor.'
      ),
      'timeout de recepción': (
        _dio(DioExceptionType.receiveTimeout),
        'No se pudo conectar al servidor.'
      ),
      'sin conexión': (
        _dio(DioExceptionType.connectionError),
        'No se pudo conectar al servidor.'
      ),
      '401': (
        _dio(DioExceptionType.badResponse, status: 401),
        'Tu sesión expiró. Inicia sesión nuevamente.'
      ),
      '403': (
        _dio(DioExceptionType.badResponse, status: 403),
        'No tienes permiso para realizar esta acción.'
      ),
      '404': (
        _dio(DioExceptionType.badResponse, status: 404),
        'Recurso no encontrado.'
      ),
      '400 con detail': (
        _dio(DioExceptionType.badResponse,
            status: 400, data: {'detail': 'Detalle del backend'}),
        'Detalle del backend'
      ),
      '400 con error de campo': (
        _dio(DioExceptionType.badResponse, status: 400, data: {
          'campo': ['Campo inválido']
        }),
        'Campo inválido'
      ),
      '400 con texto': (
        _dio(DioExceptionType.badResponse, status: 400, data: 'Texto plano'),
        'Texto plano'
      ),
      '500 sin cuerpo útil': (
        _dio(DioExceptionType.badResponse, status: 500, data: {'x': 1}),
        'Error inesperado. Intenta de nuevo.'
      ),
    };

    casos.forEach((nombre, caso) {
      test('traduce el error "$nombre" a un mensaje', () async {
        when(() => service.list()).thenThrow(caso.$1);
        final c = build();
        await loaded(c);

        expect(c.read(notificationsProvider).hasError, isTrue);
        expect(c.read(notificationsProvider).error, caso.$2);
      });
    });

    test('un error no-Dio se guarda tal cual', () async {
      when(() => service.list()).thenThrow(StateError('boom'));
      final c = build();
      await loaded(c);

      expect(c.read(notificationsProvider).error, isA<StateError>());
    });
  });

  group('markRead', () {
    test('marca como leída de forma optimista y avisa al servidor', () async {
      when(() => service.list()).thenAnswer((_) async => [_n('1'), _n('2')]);
      when(() => service.markRead('1')).thenAnswer((_) async {});
      final c = build();
      final n = await loaded(c);

      await n.markRead('1');

      final items = c.read(notificationsProvider).value!;
      expect(items.firstWhere((e) => e.id == '1').leida, isTrue);
      expect(items.firstWhere((e) => e.id == '2').leida, isFalse);
      verify(() => service.markRead('1')).called(1);
    });

    test('no hace nada con id vacío, inexistente o ya leída', () async {
      when(() => service.list())
          .thenAnswer((_) async => [_n('1', read: true)]);
      final c = build();
      final n = await loaded(c);

      await n.markRead('');
      await n.markRead('zzz');
      await n.markRead('1');

      verifyNever(() => service.markRead(any()));
    });

    test('si el servidor falla recarga la bandeja', () async {
      var llamadas = 0;
      when(() => service.list()).thenAnswer((_) async {
        llamadas++;
        return [_n('1')];
      });
      when(() => service.markRead('1')).thenThrow(StateError('fallo'));
      final c = build();
      final n = await loaded(c);
      final antes = llamadas;

      await n.markRead('1');

      expect(llamadas, antes + 1);
      // La recarga devuelve lo que dice el servidor: sigue sin leer.
      expect(c.read(notificationsProvider).value!.single.leida, isFalse);
    });
  });

  group('readAll', () {
    test('marca todas como leídas y avisa al servidor', () async {
      when(() => service.list()).thenAnswer((_) async => [_n('1'), _n('2')]);
      when(() => service.readAll()).thenAnswer((_) async {});
      final c = build();
      final n = await loaded(c);

      await n.readAll();

      expect(
          c.read(notificationsProvider).value!.every((e) => e.leida), isTrue);
      verify(() => service.readAll()).called(1);
    });

    test('si el servidor falla recarga la bandeja', () async {
      var llamadas = 0;
      when(() => service.list()).thenAnswer((_) async {
        llamadas++;
        return [_n('1')];
      });
      when(() => service.readAll()).thenThrow(StateError('fallo'));
      final c = build();
      final n = await loaded(c);
      final antes = llamadas;

      await n.readAll();

      expect(llamadas, antes + 1);
      expect(c.read(notificationsProvider).value!.single.leida, isFalse);
    });
  });

  group('unreadNotificationsCountProvider', () {
    test('entrega el contador del servidor', () async {
      when(() => service.list()).thenAnswer((_) async => []);
      when(() => service.unreadCount()).thenAnswer((_) async => 5);
      final c = build();
      await loaded(c);

      expect(await c.read(unreadNotificationsCountProvider.future), 5);
    });

    test('V-0032: al marcar como leída, el contador se vuelve a pedir cuando el servidor ya la guardó', () async {
      // El servidor: 1 sin leer hasta que confirma la lectura
      var sinLeer = 1;
      final confirma = Completer<void>();
      when(() => service.list()).thenAnswer((_) async => [_n('1')]);
      when(() => service.unreadCount()).thenAnswer((_) async => sinLeer);
      when(() => service.markRead('1')).thenAnswer((_) async {
        await confirma.future;
        sinLeer = 0;
      });
      final c = build();
      final n = await loaded(c);
      c.listen(unreadNotificationsCountProvider, (_, __) {});
      expect(await c.read(unreadNotificationsCountProvider.future), 1);

      final marcar = n.markRead('1');
      // El cambio optimista vuelve a pedir el contador antes de que el servidor confirme: todavía dice 1
      expect(await c.read(unreadNotificationsCountProvider.future), 1);
      confirma.complete();
      await marcar;
      expect(await c.read(unreadNotificationsCountProvider.future), 0);
    });

    test('V-0032: «marcar todas» también vuelve a pedir el contador al confirmar', () async {
      var sinLeer = 2;
      when(() => service.list()).thenAnswer((_) async => [_n('1'), _n('2')]);
      when(() => service.unreadCount()).thenAnswer((_) async => sinLeer);
      when(() => service.readAll()).thenAnswer((_) async => sinLeer = 0);
      final c = build();
      final n = await loaded(c);
      c.listen(unreadNotificationsCountProvider, (_, __) {});
      expect(await c.read(unreadNotificationsCountProvider.future), 2);
      await n.readAll();
      expect(await c.read(unreadNotificationsCountProvider.future), 0);
    });

    test('devuelve 0 si el servidor falla', () async {
      when(() => service.list()).thenAnswer((_) async => []);
      when(() => service.unreadCount()).thenThrow(StateError('x'));
      final c = build();
      await loaded(c);

      expect(await c.read(unreadNotificationsCountProvider.future), 0);
    });
  });

  test('si el proveedor se desecha mientras carga, la respuesta tardía no lanza error',
      () async {
    // Pasa al cerrar sesión (se invalida el estado de la persona) con la bandeja cargando
    final respuesta = Completer<List<dynamic>>();
    when(() => service.list()).thenAnswer((_) => respuesta.future);
    final c = ProviderContainer(
      overrides: [notificationsServiceProvider.overrideWithValue(service)],
    );
    c.listen(notificationsProvider, (_, __) {});
    final n = c.read(notificationsProvider.notifier);
    n.load();
    c.dispose();

    respuesta.complete([_n('1')]);
    await pumpEventQueue();

    expect(n.mounted, isFalse);
  });
}
