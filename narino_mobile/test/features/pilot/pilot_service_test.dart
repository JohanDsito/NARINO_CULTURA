import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:narino_cultura/core/network/api_client.dart';
import 'package:narino_cultura/features/pilot/data/pilot_service.dart';

import '../../support/pilot_falso.dart';

/// Responde [codigo] con [cuerpo] y anota cada petición.
class _Adaptador implements HttpClientAdapter {
  int codigo = 200;
  Object? cuerpo = sesionPilotoJson();
  final peticiones = <RequestOptions>[];

  @override
  Future<ResponseBody> fetch(RequestOptions options, Stream<Uint8List>? requestStream, Future<void>? cancelFuture) async {
    peticiones.add(options);
    return ResponseBody.fromString(jsonEncode(cuerpo), codigo, headers: {
      Headers.contentTypeHeader: [Headers.jsonContentType],
    });
  }

  @override
  void close({bool force = false}) {}
}

void main() {
  late _Adaptador adaptador;
  late Dio dio;
  late PilotService servicio;

  setUp(() {
    adaptador = _Adaptador();
    dio = Dio(BaseOptions(baseUrl: 'https://api.test'))..httpClientAdapter = adaptador;
    servicio = PilotService(dio);
  });

  test('ve la prueba con el código de ingreso en la ruta', () async {
    final sesion = await servicio.ver('ABC234');
    expect(adaptador.peticiones.single.method, 'GET');
    expect(adaptador.peticiones.single.path, '/api/v1/pilot/ABC234/');
    expect(sesion.codigo, 'P01');
  });

  test('cada acción y el enlace son un POST a su ruta', () async {
    await servicio.accion('ABC234', 'help');
    await servicio.enlazar('ABC234');
    expect([for (final p in adaptador.peticiones) '${p.method} ${p.path}'], [
      'POST /api/v1/pilot/ABC234/help/',
      'POST /api/v1/pilot/ABC234/link/',
    ]);
  });

  test('canjea el token con un POST y devuelve el código de ingreso con la prueba', () async {
    adaptador.cuerpo = {...sesionPilotoJson(), 'join_code': 'ABC234'};
    final r = await servicio.canjear('tok/1');
    expect('${adaptador.peticiones.single.method} ${adaptador.peticiones.single.path}', 'POST /api/v1/pilot/link/tok%2F1/');
    expect((r.codigo, r.sesion.codigo), ('ABC234', 'P01'));
  });

  test('una respuesta sin código de ingreso da un código vacío', () async {
    expect((await servicio.canjear('t')).codigo, '');
  });

  test('pide los textos del cuestionario', () async {
    adaptador.cuerpo = cuestionarioPilotoJson();
    final q = await servicio.cuestionario();
    expect('${adaptador.peticiones.single.method} ${adaptador.peticiones.single.path}', 'GET /api/v1/pilot/questionnaire/');
    expect(q.itemsSus, hasLength(10));
  });

  test('el consentimiento y las respuestas van a su paso con los datos', () async {
    await servicio.enviar('ABC234', 'consent', {'nombre': 'Ana'});
    await servicio.enviar('ABC234', 'answers', {'municipio': 'Pasto'});
    expect([for (final p in adaptador.peticiones) '${p.method} ${p.path} ${p.data}'], [
      'POST /api/v1/pilot/ABC234/consent/ {nombre: Ana}',
      'POST /api/v1/pilot/ABC234/answers/ {municipio: Pasto}',
    ]);
  });

  test('un código raro no se sale de la ruta', () async {
    await servicio.ver('A/B?C');
    expect(adaptador.peticiones.single.path, '/api/v1/pilot/A%2FB%3FC/');
  });

  group('rechazos de la plataforma', () {
    late int rechazos;
    late void Function() dejar;

    setUp(() {
      rechazos = 0;
      dejar = servicio.escucharRechazos(() => rechazos++);
    });

    Future<void> pedir(String ruta, int codigo) async {
      adaptador
        ..codigo = codigo
        ..cuerpo = {'detail': 'x'};
      await expectLater(dio.post(ruta), throwsA(isA<DioException>()));
    }

    test('un dato rechazado cuenta; la sesión vencida, un fallo del servidor o la propia prueba no', () async {
      for (final codigo in [400, 403, 409, 422]) {
        await pedir('/api/v1/artworks/', codigo);
      }
      await pedir('/api/v1/artworks/', 401);
      await pedir('/api/v1/artworks/', 500);
      await pedir('/api/v1/pilot/ABC234/help/', 409);
      expect(rechazos, 4);
    });

    test('al dejar de escuchar ya no cuenta', () async {
      dejar();
      await pedir('/api/v1/artworks/', 400);
      expect(rechazos, 0);
    });
  });

  test('sin Dio propio usa el cliente de la API, y solo al usarlo', () {
    ApiClient.instance.init();
    final antes = ApiClient.instance.dio.interceptors.length;
    final dejar = PilotService().escucharRechazos(() {});
    expect(ApiClient.instance.dio.interceptors.length, antes + 1);
    dejar();
    expect(ApiClient.instance.dio.interceptors.length, antes);
  });
}
