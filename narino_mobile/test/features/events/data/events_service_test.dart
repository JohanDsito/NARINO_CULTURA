import 'package:dio/dio.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:narino_cultura/core/network/api_client.dart';
import 'package:narino_cultura/features/events/data/events_service.dart';

import '../../../support/cobd_http_adapter.dart';

void main() {
  late CobdHttpAdapter http;
  late EventsService service;

  setUpAll(() => ApiClient.instance.init());

  setUp(() {
    FlutterSecureStorage.setMockInitialValues({});
    http = CobdHttpAdapter();
    ApiClient.instance.dio.httpClientAdapter = http;
    service = EventsService();
  });

  String fecha(Duration desde) =>
      DateTime.now().add(desde).toUtc().toIso8601String();

  group('getEvents', () {
    test('pide 100 por página ordenado por fecha y devuelve la lista paginada',
        () async {
      http.on('GET', '/api/v1/events/', body: {
        'results': [
          {'id': 1, 'start_date': fecha(const Duration(days: 1))},
        ],
      });

      final r = await service.getEvents();

      expect(r, hasLength(1));
      final q = http.peticiones.single.queryParameters;
      expect(q['page_size'], 100);
      expect(q['ordering'], 'start_date');
      expect(q.containsKey('event_type'), isFalse);
    });

    test('acepta una respuesta que ya es una lista', () async {
      http.on('GET', '/api/v1/events/', body: [
        {'id': 1},
        {'id': 2},
      ]);
      expect(await service.getEvents(), hasLength(2));
    });

    test('sin "results" devuelve una lista vacía', () async {
      http.on('GET', '/api/v1/events/', body: <String, dynamic>{});
      expect(await service.getEvents(), isEmpty);
    });

    test('el tipo se envía en mayúsculas como event_type', () async {
      http.on('GET', '/api/v1/events/', body: <dynamic>[]);
      await service.getEvents(tipo: 'taller');
      expect(http.peticiones.single.queryParameters['event_type'], 'TALLER');
    });

    test('mostrarPasados=false descarta los que ya terminaron', () async {
      http.on('GET', '/api/v1/events/', body: [
        {
          'id': 'pasado',
          'start_date': fecha(const Duration(days: -3)),
          'end_date': fecha(const Duration(days: -2)),
        },
        {
          'id': 'en-curso',
          'start_date': fecha(const Duration(hours: -1)),
          'end_date': fecha(const Duration(hours: 1)),
        },
        {
          'id': 'sin-fin-futuro',
          'start_date': fecha(const Duration(days: 2)),
        },
        {'id': 'sin-fechas'},
        {
          'id': 'sin-fin-pasado',
          'start_date': fecha(const Duration(days: -5)),
        },
      ]);

      final r = await service.getEvents(mostrarPasados: false);

      expect(r.map((e) => (e as Map)['id']),
          ['en-curso', 'sin-fin-futuro']);
    });

    test('mostrarPasados=true los conserva todos', () async {
      http.on('GET', '/api/v1/events/', body: [
        {'id': 'a', 'end_date': fecha(const Duration(days: -2))},
        {'id': 'b'},
      ]);
      expect(await service.getEvents(mostrarPasados: true), hasLength(2));
    });

    test('un error del servidor se propaga como DioException', () async {
      http.on('GET', '/api/v1/events/', status: 500, body: {'detail': 'x'});
      expect(service.getEvents(), throwsA(isA<DioException>()));
    });
  });

  test('getEventDetail pide el evento por id', () async {
    http.on('GET', '/api/v1/events/7/', body: {'id': 7, 'title': 'Feria'});
    final r = await service.getEventDetail('7');
    expect(r['title'], 'Feria');
  });

  test('registerToEvent hace POST a /register/', () async {
    http.on('POST', '/api/v1/events/7/register/', status: 201, body: {});
    await service.registerToEvent('7');
    expect(http.de('POST', '/api/v1/events/7/register/'), hasLength(1));
  });

  test('unregisterFromEvent hace DELETE a /register/', () async {
    http.on('DELETE', '/api/v1/events/7/register/', status: 204, body: null);
    await service.unregisterFromEvent('7');
    expect(http.de('DELETE', '/api/v1/events/7/register/'), hasLength(1));
  });

  group('updateEvent', () {
    test('manda PATCH con solo los cambios, como JSON', () async {
      http.on('PATCH', '/api/v1/events/7/', body: {'id': 7});

      final r = await service.updateEvent('7', {'title': 'Nuevo'});

      expect(r['id'], 7);
      final o = http.de('PATCH', '/api/v1/events/7/').single;
      expect(o.data, {'title': 'Nuevo'});
    });

    test('con la foto de un afiche nuevo manda multipart con el archivo en flyer', () async {
      http.on('PATCH', '/api/v1/events/7/', body: {'id': 7});

      await service.updateEvent('7', {'location': 'Pasto'},
          flyerBytes: [1, 2], flyerNombre: 'nuevo.png');
      final o = http.peticiones.last;
      expect(o.contentType, startsWith('multipart/form-data'));
      final form = o.data as FormData;
      expect(Map.fromEntries(form.fields), {'location': 'Pasto'});
      expect(form.files.single.key, 'flyer');
      expect(form.files.single.value.filename, 'nuevo.png');

      await service.updateEvent('7', const {}, flyerBytes: [3]);
      expect((http.peticiones.last.data as FormData).files.single.value.filename,
          'afiche.jpg');

      await service.updateEvent('7', {'title': 'X'}, flyerBytes: []);
      expect(http.peticiones.last.data, {'title': 'X'});
    });
  });

  test('deleteEvent hace DELETE al evento', () async {
    http.on('DELETE', '/api/v1/events/7/', status: 204, body: null);
    await service.deleteEvent('7');
    expect(http.de('DELETE', '/api/v1/events/7/'), hasLength(1));
  });

  group('publishEvent', () {
    test('con la foto del afiche manda multipart: el archivo en flyer y los campos como texto', () async {
      http.on('POST', '/api/v1/events/', status: 201, body: {'id': 10});

      await service.publishEvent(
        nombre: 'Concierto',
        tipo: 'concierto',
        fecha: '2030-05-01T19:00:00Z',
        lugar: 'Pasto',
        imageUrl: '',
        isPublished: true,
        flyerBytes: [1, 2, 3],
        flyerNombre: 'afiche.png',
      );

      final o = http.peticiones.single;
      expect(o.contentType, startsWith('multipart/form-data'));
      final form = o.data as FormData;
      final campos = Map.fromEntries(form.fields);
      expect(campos['title'], 'Concierto');
      expect(campos['start_date'], '2030-05-01T19:00:00.000Z');
      expect(campos['end_date'], '2030-05-01T21:00:00.000Z');
      expect(campos['is_published'], 'true');
      expect(campos.containsKey('image_url'), isFalse);
      expect(form.files.single.key, 'flyer');
      expect(form.files.single.value.filename, 'afiche.png');
      expect(form.files.single.value.length, 3);
    });

    test('sin nombre de archivo usa afiche.jpg, y una foto vacía se manda como JSON', () async {
      http.on('POST', '/api/v1/events/', status: 201, body: {'id': 11});

      await service.publishEvent(
          nombre: 'A', tipo: 'otro', fecha: '2030-05-01T19:00:00Z', lugar: 'Pasto', flyerBytes: [9]);
      expect((http.peticiones.last.data as FormData).files.single.value.filename, 'afiche.jpg');

      await service.publishEvent(
          nombre: 'A', tipo: 'otro', fecha: '2030-05-01T19:00:00Z', lugar: 'Pasto', flyerBytes: []);
      expect(http.peticiones.last.data, isA<Map>());
    });

    test('arma el cuerpo del backend con fin = inicio + duración', () async {
      http.on('POST', '/api/v1/events/', status: 201, body: {'id': 9});

      final r = await service.publishEvent(
        nombre: 'Concierto',
        tipo: 'concierto',
        fecha: '2030-05-01T19:00:00Z',
        lugar: 'Pasto',
        descripcion: 'Una noche',
        imageUrl: 'https://img/x.png',
        ticketUrl: 'https://entradas.test/x',
        isPublished: true,
        duracion: const Duration(hours: 3),
      );

      expect(r['id'], 9);
      final body = http.peticiones.single.data as Map;
      expect(body['title'], 'Concierto');
      expect(body['event_type'], 'CONCIERTO');
      expect(body['start_date'], '2030-05-01T19:00:00.000Z');
      expect(body['end_date'], '2030-05-01T22:00:00.000Z');
      expect(body['location'], 'Pasto');
      expect(body['description'], 'Una noche');
      expect(body['image_url'], 'https://img/x.png');
      expect(body['ticket_url'], 'https://entradas.test/x');
      expect(body['is_published'], isTrue);
    });

    test('un tipo desconocido se envía como OTRO y se omiten campos vacíos',
        () async {
      http.on('POST', '/api/v1/events/', status: 201, body: {'id': 9});

      await service.publishEvent(
        nombre: 'X',
        tipo: 'carnaval',
        fecha: '2030-05-01T19:00:00Z',
        lugar: 'Pasto',
        descripcion: '',
        imageUrl: '',
        ticketUrl: '',
      );

      final body = http.peticiones.single.data as Map;
      expect(body['event_type'], 'OTRO');
      expect(body.containsKey('description'), isFalse);
      expect(body.containsKey('image_url'), isFalse);
      expect(body.containsKey('ticket_url'), isFalse);
      expect(body['is_published'], isFalse);
    });

    test('una fecha ilegible usa la hora actual en vez de fallar', () async {
      http.on('POST', '/api/v1/events/', status: 201, body: {'id': 9});
      await service.publishEvent(
          nombre: 'X', tipo: 'feria', fecha: 'no-es-fecha', lugar: 'Pasto');
      final body = http.peticiones.single.data as Map;
      final inicio = DateTime.parse(body['start_date'] as String);
      expect(inicio.difference(DateTime.now().toUtc()).inMinutes.abs(), 0);
    });
  });
}
