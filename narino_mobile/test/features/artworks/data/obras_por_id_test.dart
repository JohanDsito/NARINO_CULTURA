import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:narino_cultura/core/constants/api_constants.dart';
import 'package:narino_cultura/features/artworks/data/obras_por_id.dart';

import '../../../support/cobd_http_adapter.dart';

void main() {
  late Dio dio;
  late CobdHttpAdapter http;
  const pagina2 = 'https://api.test/api/v1/artworks/?page=2';

  setUp(() {
    http = CobdHttpAdapter();
    dio = Dio(BaseOptions(baseUrl: 'https://api.test'))..httpClientAdapter = http;
  });

  test('sin ids no consulta nada', () async {
    expect(await obrasPorId(dio, {}, const [(query: {}, maxPaginas: 3)]), isEmpty);
    expect(http.peticiones, isEmpty);
  });

  test('hace los recorridos en orden y deja de buscar cuando las encontró todas', () async {
    http.onCall('GET', ApiConstants.artworks, (o) {
      // Primer recorrido (en subasta): solo trae la obra a; el segundo (catálogo) trae b
      final enSubasta = o.queryParameters['status'] == 'EN_SUBASTA';
      return CobdRespuesta(200, {
        'next': enSubasta ? null : pagina2,
        'results': [
          if (enSubasta) {'id': 'a', 'title': 'A'} else {'id': 'x'},
        ],
      });
    });
    http.on('GET', pagina2, body: {'next': 'https://api.test/api/v1/artworks/?page=3', 'results': [{'id': 'b', 'title': 'B'}]});

    final obras = await obrasPorId(dio, {'a', 'b'}, const [
      (query: {'status': 'EN_SUBASTA'}, maxPaginas: 3),
      (query: {'page_size': 100}, maxPaginas: 3),
    ]);
    expect(obras.keys, unorderedEquals(['a', 'b']));
    expect(obras['b']!['title'], 'B');
    // La página 3 no se pide: ya estaban todas
    expect(http.peticiones, hasLength(3));
  });

  test('si ya están todas tras el primer recorrido, no hace el segundo', () async {
    http.on('GET', ApiConstants.artworks, body: {'next': null, 'results': [{'id': 'a'}]});
    await obrasPorId(dio, {'a'}, const [
      (query: {'status': 'EN_SUBASTA'}, maxPaginas: 3),
      (query: {'page_size': 100}, maxPaginas: 3),
    ]);
    expect(http.peticiones, hasLength(1));
  });

  test('si una página falla, devuelve lo que alcanzó a encontrar', () async {
    http.on('GET', ApiConstants.artworks, body: {'next': pagina2, 'results': [{'id': 'a'}]});
    http.on('GET', pagina2, status: 500, body: {});
    final obras = await obrasPorId(dio, {'a', 'b'}, const [(query: {}, maxPaginas: 5)]);
    expect(obras.keys, ['a']);
  });
}
