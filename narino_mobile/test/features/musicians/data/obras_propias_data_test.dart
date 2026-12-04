import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:narino_cultura/core/constants/api_constants.dart';
import 'package:narino_cultura/core/network/api_client.dart';
import 'package:narino_cultura/core/network/api_error.dart';
import 'package:narino_cultura/features/musicians/data/musician_repository.dart';
import 'package:narino_cultura/features/musicians/data/musician_service.dart';

import '../../../support/cobd_http_adapter.dart';

void main() {
  late CobdHttpAdapter http;
  const ruta = '/api/v1/musicians/works/w1/';

  setUpAll(() => ApiClient.instance.init());

  setUp(() {
    FlutterSecureStorage.setMockInitialValues({});
    http = CobdHttpAdapter();
    ApiClient.instance.dio.httpClientAdapter = http;
  });

  test('la constante de la obra lleva {id}', () {
    expect(ApiConstants.musicianWorkDetail, '/api/v1/musicians/works/{id}/');
  });

  test('el servicio edita con PATCH y borra con DELETE en la misma ruta',
      () async {
    http
      ..on('PATCH', ruta, body: {'id': 'w1', 'title': 'Nuevo'})
      ..on('DELETE', ruta, status: 204, body: null);

    final r = await MusicianService().updateWork('w1', {'title': 'Nuevo'});
    await MusicianService().deleteWork('w1');

    expect(r['title'], 'Nuevo');
    expect(http.de('PATCH', ruta).single.data, {'title': 'Nuevo'});
    expect(http.de('DELETE', ruta), hasLength(1));
  });

  test('el repositorio devuelve la obra editada', () async {
    http.on('PATCH', ruta, body: {'id': 'w1', 'title': 'Nuevo'});
    final o = await MusicianRepository().updateWork('w1', {'title': 'Nuevo'});
    expect(o.id, 'w1');
    expect(o.title, 'Nuevo');
  });

  test('el repositorio borra la obra', () async {
    http.on('DELETE', ruta, status: 204, body: null);
    await MusicianRepository().deleteWork('w1');
    expect(http.de('DELETE', ruta), hasLength(1));
  });

  test('los errores del servidor llegan como mensaje para la persona', () async {
    http
      ..on('PATCH', ruta, status: 500, body: {})
      ..on('DELETE', ruta, status: 404, body: {});
    await expectLater(MusicianRepository().updateWork('w1', {'title': 'x'}),
        throwsA(ApiError.errorServidor));
    await expectLater(
        MusicianRepository().deleteWork('w1'), throwsA('Obra no encontrada.'));
  });

  group('vista de una obra', () {
    const rutaVista = '/api/v1/musicians/works/w1/view/';

    test('el servicio la registra con POST a /view/', () async {
      http.on('POST', rutaVista, body: {'detail': 'Vista registrada.'});
      await MusicianService().registerWorkView('w1');
      expect(ApiConstants.musicianWorkView, '/api/v1/musicians/works/{id}/view/');
      expect(http.de('POST', rutaVista), hasLength(1));
    });

    test('el repositorio la registra y traduce un 404', () async {
      http.on('POST', rutaVista, body: {'detail': 'Vista registrada.'});
      await MusicianRepository().registerWorkView('w1');
      expect(http.de('POST', rutaVista), hasLength(1));

      http.on('POST', rutaVista, status: 404, body: {'detail': 'Obra no encontrada.'});
      await expectLater(MusicianRepository().registerWorkView('w1'),
          throwsA('Obra no encontrada.'));
    });
  });
}
