import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:narino_cultura/core/constants/api_constants.dart';
import 'package:narino_cultura/core/network/api_client.dart';
import 'package:narino_cultura/core/network/api_error.dart';
import 'package:narino_cultura/features/artists/data/artist_directory_repository.dart';
import 'package:narino_cultura/features/artists/data/artist_directory_service.dart';

import '../../support/cobd_http_adapter.dart';

Map<String, Object?> _artista(String slug, String nombre) => {
      'slug': slug,
      'artistic_name': nombre,
      'discipline': 'Pintura',
      'city': 'Pasto',
    };

void main() {
  late CobdHttpAdapter http;

  setUpAll(() => ApiClient.instance.init());

  setUp(() {
    FlutterSecureStorage.setMockInitialValues({});
    http = CobdHttpAdapter();
    ApiClient.instance.dio.httpClientAdapter = http;
  });

  group('servicio', () {
    test('pide la página y la búsqueda, y avisa si hay otra página', () async {
      http.on('GET', ApiConstants.artists, body: {
        'count': 45,
        'next': 'https://x/api/v1/artists/?page=3',
        'results': [_artista('ana', 'Ana')],
      });

      final r =
          await ArtistDirectoryService().getArtists(search: 'ana', page: 2);

      expect(r.count, 45);
      expect(r.hasMore, isTrue);
      expect(r.results, hasLength(1));
      expect(
          http.peticiones.single.queryParameters, {'search': 'ana', 'page': 2});
    });

    test('sin búsqueda no manda search y sin next no hay más páginas',
        () async {
      http.on('GET', ApiConstants.artists, body: {
        'count': 1,
        'next': null,
        'results': [_artista('ana', 'Ana')]
      });

      final r = await ArtistDirectoryService().getArtists(search: '');

      expect(r.hasMore, isFalse);
      expect(http.peticiones.single.queryParameters, {'page': 1});
    });

    test('una respuesta sin count usa el largo de la lista', () async {
      http.on('GET', ApiConstants.artists, body: {
        'results': [_artista('ana', 'Ana'), _artista('luis', 'Luis')]
      });
      final r = await ArtistDirectoryService().getArtists();
      expect(r.count, 2);
    });

    test('un mapa sin results o una lista simple también se aceptan', () async {
      http.on('GET', ApiConstants.artists, body: {'count': 0});
      expect((await ArtistDirectoryService().getArtists()).results, isEmpty);

      http.on('GET', ApiConstants.artists, body: [_artista('ana', 'Ana')]);
      final r = await ArtistDirectoryService().getArtists();
      expect(r.results, hasLength(1));
      expect(r.hasMore, isFalse);

      http.on('GET', ApiConstants.artists, body: 'raro');
      expect((await ArtistDirectoryService().getArtists()).results, isEmpty);
    });
  });

  group('repositorio', () {
    test('convierte las filas en perfiles y descarta lo que no es un objeto',
        () async {
      http.on('GET', ApiConstants.artists, body: {
        'count': 2,
        'next': null,
        'results': [_artista('ana-perez', 'Ana Pérez'), 'basura'],
      });

      final r = await ArtistDirectoryRepository().getArtists();

      expect(r.artists, hasLength(1));
      expect(r.artists.single.id, 'ana-perez');
      expect(r.artists.single.nombreArtistico, 'Ana Pérez');
      expect(r.total, 2);
      expect(r.hasMore, isFalse);
    });

    test('traduce los errores de red a un mensaje para la persona', () async {
      http.on('GET', ApiConstants.artists, status: 500, body: {});
      await expectLater(ArtistDirectoryRepository().getArtists(),
          throwsA(ApiError.errorServidor));
    });

    test('V-0034: pasa los filtros y trae las opciones para filtrar', () async {
      http.on('GET', ApiConstants.artists,
          body: {'count': 0, 'next': null, 'results': []});
      await ArtistDirectoryRepository().getArtists(
          search: 'ana', filtros: const {'city': 'Pasto', 'endorsed': 'true'});
      expect(http.peticiones.single.queryParameters,
          {'search': 'ana', 'city': 'Pasto', 'endorsed': 'true', 'page': 1});

      http.on('GET', ApiConstants.artistFilterOptions, body: {
        'disciplines': ['Pintura', 7],
        'cities': ['Pasto'],
        'services': 'raro',
      });
      final o = await ArtistDirectoryRepository().getFilterOptions();
      expect(o.disciplinas, ['Pintura']);
      expect(o.ciudades, ['Pasto']);
      expect(o.oficios, isEmpty);
    });

    test('V-0034: opciones con una respuesta rara o con error', () async {
      http.on('GET', ApiConstants.artistFilterOptions, body: 'raro');
      final o = await ArtistDirectoryRepository().getFilterOptions();
      expect(o.disciplinas, isEmpty);

      http.on('GET', ApiConstants.artistFilterOptions, status: 500, body: {});
      await expectLater(ArtistDirectoryRepository().getFilterOptions(),
          throwsA(ApiError.errorServidor));
    });

    test('acepta un servicio inyectado', () {
      expect(ArtistDirectoryRepository(service: ArtistDirectoryService()),
          isA<ArtistDirectoryRepository>());
    });
  });
}
