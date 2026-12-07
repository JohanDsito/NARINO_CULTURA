import 'package:dio/dio.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:narino_cultura/core/network/api_client.dart';
import 'package:narino_cultura/features/musicians/data/musician_repository.dart';
import 'package:narino_cultura/features/musicians/data/musician_service.dart';

import '../../../support/cobd_http_adapter.dart';

class _MockService extends Mock implements MusicianService {}

void main() {
  group('MusicianService.getWorksCatalog', () {
    late CobdHttpAdapter http;
    late MusicianService service;
    const url = '/api/v1/musicians/works/catalog/';

    setUpAll(() => ApiClient.instance.init());

    setUp(() {
      FlutterSecureStorage.setMockInitialValues({});
      http = CobdHttpAdapter();
      ApiClient.instance.dio.httpClientAdapter = http;
      service = MusicianService();
    });

    test('pide la ruta pública con la búsqueda y la página', () async {
      http.on('GET', url, body: {'count': 0, 'results': []});
      await service.getWorksCatalog(search: 'guaneña', page: 3);
      expect(http.peticiones.single.path, endsWith(url));
      expect(http.peticiones.single.queryParameters,
          {'search': 'guaneña', 'page': 3});
    });

    test('sin búsqueda solo manda la página', () async {
      http.on('GET', url, body: {'results': []});
      await service.getWorksCatalog(search: '');
      expect(http.peticiones.single.queryParameters, {'page': 1});
    });

    test('una lista sin paginar se envuelve en results', () async {
      http.on('GET', url, body: [
        {'id': 'w1'}
      ]);
      expect(await service.getWorksCatalog(), {
        'results': [
          {'id': 'w1'}
        ],
        'count': 0,
      });
    });

    test('una respuesta que no es lista ni mapa da una página vacía', () async {
      http.on('GET', url, body: 'nada');
      expect(await service.getWorksCatalog(), {'results': [], 'count': 0});
    });
  });

  group('MusicianRepository.getWorksCatalog', () {
    late _MockService service;
    late MusicianRepository repo;

    setUp(() {
      service = _MockService();
      repo = MusicianRepository(service: service);
    });

    test('convierte cada obra con su músico, ignora lo que no es mapa y lee el total y si hay más',
        () async {
      when(() => service.getWorksCatalog(search: 'gal', page: 2))
          .thenAnswer((_) async => {
                'count': 25,
                'next': 'http://api/x?page=3',
                'results': [
                  {
                    'id': 'w9',
                    'title': 'Guaneña',
                    'work_type': 'LIVE',
                    'created_at': '2026-12-06T15:00:00Z',
                    'musician_name': 'Banda del Galeras',
                    'musician_slug': 'banda-del-galeras',
                    'musician_image_url': 'https://img.test/b.jpg',
                  },
                  'basura',
                ],
              });

      final p = await repo.getWorksCatalog(search: 'gal', page: 2);

      expect(p.total, 25);
      expect(p.hasMore, isTrue);
      expect(p.obras, hasLength(1));
      final o = p.obras.single;
      expect(o.obra.title, 'Guaneña');
      expect(o.obra.workType, 'LIVE');
      expect(o.musicianName, 'Banda del Galeras');
      expect(o.musicianSlug, 'banda-del-galeras');
      expect(o.musicianImageUrl, 'https://img.test/b.jpg');
    });

    test('sin count ni next: el total es lo que llegó y no hay más', () async {
      when(() => service.getWorksCatalog(search: null, page: 1))
          .thenAnswer((_) async => {
                'results': [
                  {'id': 'a'},
                  {'id': 'b'}
                ]
              });
      final p = await repo.getWorksCatalog();
      expect(p.total, 2);
      expect(p.hasMore, isFalse);
    });

    test('un error de red se traduce a un mensaje para la persona', () async {
      final o = RequestOptions(path: '/x');
      when(() => service.getWorksCatalog(search: null, page: 1)).thenThrow(
          DioException(
              requestOptions: o,
              type: DioExceptionType.badResponse,
              response: Response(requestOptions: o, statusCode: 404)));
      expect(repo.getWorksCatalog(), throwsA('Músico no encontrado.'));
    });
  });
}
