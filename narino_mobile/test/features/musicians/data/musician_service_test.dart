import 'package:dio/dio.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:narino_cultura/core/network/api_client.dart';
import 'package:narino_cultura/features/musicians/data/musician_service.dart';

import '../../../support/cobd_http_adapter.dart';

void main() {
  late CobdHttpAdapter http;
  late MusicianService service;
  const base = '/api/v1/musicians';

  setUpAll(() => ApiClient.instance.init());

  setUp(() {
    FlutterSecureStorage.setMockInitialValues({});
    http = CobdHttpAdapter();
    ApiClient.instance.dio.httpClientAdapter = http;
    service = MusicianService();
  });

  group('getMusicians', () {
    test('envía la búsqueda, los filtros del directorio y la página (V-0034)',
        () async {
      http.on('GET', '$base/', body: {'results': [], 'count': 0});
      await service.getMusicians(
          search: 'ana',
          filtros: {
            'genre': 'rock',
            'city': 'Pasto',
            'aggregation_type': 'BANDA',
            'is_verified': 'true',
            'ordering': '-followers_count',
          },
          page: 2);
      expect(http.peticiones.single.queryParameters, {
        'search': 'ana',
        'genre': 'rock',
        'city': 'Pasto',
        'aggregation_type': 'BANDA',
        'is_verified': 'true',
        'ordering': '-followers_count',
        'page': 2,
      });
    });

    test('sin búsqueda ni filtros solo manda la página', () async {
      http.on('GET', '$base/', body: {'results': []});
      await service.getMusicians(search: '');
      expect(http.peticiones.single.queryParameters, {'page': 1});
    });

    test('si el backend devuelve una lista la envuelve en results', () async {
      http.on('GET', '$base/', body: [
        {'slug': 'a'}
      ]);
      final r = await service.getMusicians();
      expect(r['results'], hasLength(1));
      expect(r['count'], 0);
    });

    test('si devuelve algo inesperado, results queda vacío', () async {
      http.on('GET', '$base/', body: 'raro');
      expect((await service.getMusicians())['results'], isEmpty);
    });
  });

  test('getFilterCities da las ciudades; una respuesta rara, ninguna (V-0034)',
      () async {
    http.on('GET', '$base/filter-options/', body: {
      'cities': ['Ipiales', 'Pasto', 3]
    });
    expect(await service.getFilterCities(), ['Ipiales', 'Pasto']);
    http.on('GET', '$base/filter-options/', body: {'cities': 'Pasto'});
    expect(await service.getFilterCities(), isEmpty);
    http.on('GET', '$base/filter-options/', body: 'raro');
    expect(await service.getFilterCities(), isEmpty);
  });

  test('getMusicianDetail pide por slug', () async {
    http.on('GET', '$base/ana/', body: {'slug': 'ana'});
    expect((await service.getMusicianDetail('ana'))['slug'], 'ana');
  });

  group('toggleFollow', () {
    test('lee is_following', () async {
      http.on('POST', '$base/ana/follow/', body: {'is_following': true});
      expect(await service.toggleFollow('ana'), isTrue);
    });

    test('acepta following como alternativa', () async {
      http.on('POST', '$base/ana/follow/', body: {'following': true});
      expect(await service.toggleFollow('ana'), isTrue);
    });

    test('sin campo reconocible es false; con cuerpo no-mapa también',
        () async {
      http.on('POST', '$base/ana/follow/', body: <String, dynamic>{});
      expect(await service.toggleFollow('ana'), isFalse);
      http.on('POST', '$base/ana/follow/', body: 'ok');
      expect(await service.toggleFollow('ana'), isFalse);
    });
  });

  test('addWork envía el payload a works/add/', () async {
    http.on('POST', '$base/ana/works/add/', status: 201, body: {'id': 'w1'});
    final r = await service.addWork('ana', {'title': 'Canción'});
    expect(r['id'], 'w1');
    expect((http.peticiones.single.data as Map)['title'], 'Canción');
  });

  group('listas (works, reviews, genres)', () {
    final casos = <String, Future<List<dynamic>> Function(MusicianService)>{
      '$base/ana/works/': (s) => s.getMusicianWorks('ana'),
      '$base/ana/reviews/': (s) => s.getMusicianReviews('ana'),
      '$base/genres/': (s) => s.getGenres(),
    };
    casos.forEach((ruta, llamar) {
      test('$ruta acepta lista, paginado y vacío', () async {
        http.on('GET', ruta, body: [1, 2]);
        expect(await llamar(service), [1, 2]);
        http.on('GET', ruta, body: {
          'results': [3]
        });
        expect(await llamar(service), [3]);
        http.on('GET', ruta, body: {'otra': 1});
        expect(await llamar(service), isEmpty);
      });
    });
  });

  group('getFollowingSlugs', () {
    test('lee slugs de una lista y de results, ignorando los vacíos', () async {
      http.on('GET', '$base/following/', body: [
        {'slug': 'a'},
        {'slug': ''},
        {'nombre': 'sin slug'},
        'texto',
      ]);
      expect(await service.getFollowingSlugs(), ['a']);
      http.on('GET', '$base/following/', body: {
        'results': [
          {'slug': 'b'}
        ]
      });
      expect(await service.getFollowingSlugs(), ['b']);
    });

    test('otra forma de respuesta da lista vacía', () async {
      http.on('GET', '$base/following/', body: {'x': 1});
      expect(await service.getFollowingSlugs(), isEmpty);
      http.on('GET', '$base/following/', body: 5);
      expect(await service.getFollowingSlugs(), isEmpty);
    });
  });

  group('addReview', () {
    test('envía rating y comentario recortado', () async {
      http.on('POST', '$base/ana/reviews/', status: 201, body: {'id': 'r'});
      await service.addReview('ana', 5, '  Genial  ');
      expect(http.peticiones.single.data, {'rating': 5, 'comment': 'Genial'});
    });

    test('sin comentario o en blanco no envía comment', () async {
      http.on('POST', '$base/ana/reviews/', status: 201, body: {'id': 'r'});
      await service.addReview('ana', 4, null);
      await service.addReview('ana', 3, '   ');
      expect(http.peticiones[0].data, {'rating': 4});
      expect(http.peticiones[1].data, {'rating': 3});
    });
  });

  group('perfil propio', () {
    test('getMyProfile devuelve el mapa', () async {
      http.on('GET', '$base/me/', body: {'slug': 'yo'});
      expect((await service.getMyProfile())!['slug'], 'yo');
    });

    test('404 significa que aún no tiene perfil', () async {
      expect(await service.getMyProfile(), isNull);
    });

    test('otros errores se propagan', () async {
      http.on('GET', '$base/me/', status: 500, body: {});
      expect(service.getMyProfile(), throwsA(isA<DioException>()));
    });

    test('saveMyProfile sin slug crea con POST', () async {
      http.on('POST', '$base/', status: 201, body: {'slug': 'nuevo'});
      final r = await service.saveMyProfile(
          artisticName: 'Ana', aggregationType: 'DUO', genreIds: [1, 2]);
      expect(r['slug'], 'nuevo');
      expect(http.peticiones.single.data, {
        'artistic_name': 'Ana',
        'aggregation_type': 'DUO',
        'genre_ids': [1, 2],
      });
    });

    test('saveMyProfile con slug actualiza con PATCH y omite campos vacíos',
        () async {
      http.on('PATCH', '$base/ana/', body: {'slug': 'ana'});
      await service.saveMyProfile(
          artisticName: 'Ana', genreIds: [], existingSlug: 'ana');
      expect(http.de('PATCH', '$base/ana/'), hasLength(1));
      expect(http.peticiones.single.data, {'artistic_name': 'Ana'});
    });

    test('#512: manda los enlaces y el contacto con los nombres del backend',
        () async {
      http.on('PATCH', '$base/ana/', body: {'slug': 'ana'});
      await service.saveMyProfile(
          artisticName: 'Ana',
          existingSlug: 'ana',
          enlacesYContacto: {'website_url': 'https://ana.co', 'phone': ''});
      expect(http.peticiones.single.data, {
        'artistic_name': 'Ana',
        'website_url': 'https://ana.co',
        'phone': ''
      });
    });

    test('un slug vacío cuenta como sin perfil', () async {
      http.on('POST', '$base/', status: 201, body: {'slug': 'n'});
      await service.saveMyProfile(artisticName: 'Ana', existingSlug: '');
      expect(http.de('POST', '$base/'), hasLength(1));
    });
  });
}
