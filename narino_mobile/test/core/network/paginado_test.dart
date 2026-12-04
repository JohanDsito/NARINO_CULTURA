import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:narino_cultura/core/network/paginado.dart';

import '../../support/cobd_http_adapter.dart';

void main() {
  group('resultadosDe', () {
    test('lista simple, paginada o cualquier otra cosa', () {
      expect(resultadosDe([1, 2]), [1, 2]);
      expect(resultadosDe({'count': 2, 'results': [3, 4]}), [3, 4]);
      // Texto, null, un mapa sin results o con results que no es lista: vacía en vez de romper
      for (final raro in <Object?>['<html>', null, {'detail': 'x'}, {'results': 'x'}, 7]) {
        expect(resultadosDe(raro), isEmpty, reason: '$raro');
      }
    });
  });

  group('siguienteDe', () {
    test('la URL de next, o null si no hay más', () {
      expect(siguienteDe({'next': 'https://api.test/p/?page=2'}), 'https://api.test/p/?page=2');
      for (final sin in <Object?>[{'next': null}, {'next': ''}, {}, [1], null]) {
        expect(siguienteDe(sin), isNull, reason: '$sin');
      }
    });
  });

  group('recorrerPaginas', () {
    late Dio dio;
    late CobdHttpAdapter http;
    const pagina2 = 'https://api.test/api/v1/cosas/?page=2';
    const pagina3 = 'https://api.test/api/v1/cosas/?page=3';

    setUp(() {
      http = CobdHttpAdapter();
      dio = Dio(BaseOptions(baseUrl: 'https://api.test'))..httpClientAdapter = http;
      http.on('GET', '/api/v1/cosas/', body: {
        'next': pagina2,
        'results': [{'id': 1}, 'no es un mapa', {'id': 2}],
      });
      http.on('GET', pagina2, body: {'next': pagina3, 'results': [{'id': 3}]});
      http.on('GET', pagina3, body: {'next': null, 'results': [{'id': 4}]});
    });

    test('sigue next hasta el final; los parámetros van solo en la primera petición', () async {
      final ids = <Object?>[];
      await recorrerPaginas(dio, '/api/v1/cosas/', query: {'page_size': 100}, alElemento: (e) {
        ids.add(e['id']);
        return true;
      });
      expect(ids, [1, 2, 3, 4]);
      expect(http.peticiones.map((o) => o.path), ['/api/v1/cosas/', pagina2, pagina3]);
      expect(http.peticiones.first.queryParameters, {'page_size': 100});
      expect(http.peticiones[1].queryParameters, isEmpty);
    });

    test('se detiene en maxPaginas', () async {
      final ids = <Object?>[];
      await recorrerPaginas(dio, '/api/v1/cosas/', maxPaginas: 2, alElemento: (e) => (ids..add(e['id'])).isNotEmpty);
      expect(ids, [1, 2, 3]);
      expect(http.peticiones, hasLength(2));
    });

    test('se detiene cuando alElemento devuelve false, sin pedir más páginas', () async {
      final ids = <Object?>[];
      await recorrerPaginas(dio, '/api/v1/cosas/', alElemento: (e) {
        ids.add(e['id']);
        return e['id'] != 2;
      });
      expect(ids, [1, 2]);
      expect(http.peticiones, hasLength(1));
    });

    test('una respuesta que no es una lista paginada termina el recorrido', () async {
      http.on('GET', '/api/v1/raro/', body: 'texto');
      var llamadas = 0;
      await recorrerPaginas(dio, '/api/v1/raro/', alElemento: (_) => (++llamadas) > 0);
      expect(llamadas, 0);
      expect(http.peticiones, hasLength(1));
    });
  });
}
