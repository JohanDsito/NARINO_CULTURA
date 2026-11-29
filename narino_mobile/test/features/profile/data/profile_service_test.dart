import 'dart:io';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:narino_cultura/core/constants/api_constants.dart';
import 'package:narino_cultura/core/network/api_client.dart';
import 'package:narino_cultura/features/profile/data/profile_service.dart';

import '../../../support/profile_fake_http_adapter.dart';

const _uuid = '123e4567-e89b-12d3-a456-426614174000';

void main() {
  late ProfileFakeHttpAdapter adapter;
  late ProfileService service;
  late Directory tmp;
  late File file;

  setUpAll(() {
    ApiClient.instance.init();
    tmp = Directory.systemTemp.createTempSync('profile_service_test');
    file = File('${tmp.path}${Platform.pathSeparator}foto.png')
      ..writeAsBytesSync([1, 2, 3]);
  });

  tearDownAll(() => tmp.deleteSync(recursive: true));

  setUp(() {
    adapter = ProfileFakeHttpAdapter();
    service = ProfileService(dio: Dio()..httpClientAdapter = adapter);
  });

  String detail(String slug) =>
      ApiConstants.artistDetail.replaceAll('{id}', slug);

  group('getMyProfile', () {
    test('un usuario que no es artista recibe solo sus datos', () async {
      adapter.on('GET', ApiConstants.myProfile,
          data: {'id': 'u1', 'role': 'comprador', 'first_name': 'Ana'});

      final data = await service.getMyProfile();

      expect(data['first_name'], 'Ana');
      expect(adapter.callsTo('GET', ApiConstants.artistMe), isEmpty);
    });

    test('un artista recibe /artists/me/ completado con avatar y verificación',
        () async {
      adapter
        ..on('GET', ApiConstants.myProfile, data: {
          'id': 'u1',
          'role': 'Artista',
          'avatar_url': 'http://img/a.png',
          'is_verified': true,
        })
        ..on('GET', ApiConstants.artistMe,
            data: {'slug': 'ana', 'artworks_count': 4});

      final data = await service.getMyProfile();

      expect(data['slug'], 'ana');
      expect(data['avatar_url'], 'http://img/a.png');
      expect(data['is_verified'], true);
    });

    test('404 propio de /artists/me/ (sin perfil) devuelve datos del usuario',
        () async {
      adapter
        ..on('GET', ApiConstants.myProfile,
            data: {'id': 'u1', 'role': 'artista'})
        ..on('GET', ApiConstants.artistMe,
            status: 404, data: {'detail': 'No tienes perfil de artista.'});

      final data = await service.getMyProfile();

      expect(data['id'], 'u1');
      expect(adapter.callsTo('GET', ApiConstants.artworks), isEmpty);
    });

    test('otro 404 usa el respaldo: obras propias y detalle por slug',
        () async {
      adapter
        ..on('GET', ApiConstants.myProfile,
            data: {'id': 'u1', 'role': 'artista', 'avatar_url': 'av'})
        ..on('GET', ApiConstants.artistMe, status: 404, data: 'no hay')
        ..on('GET', ApiConstants.artworks, data: {
          'count': 7,
          'results': [
            {'artist_slug': 'ana'}
          ]
        })
        ..on('GET', detail('ana'), data: {'slug': 'ana'});

      final data = await service.getMyProfile();

      expect(data['slug'], 'ana');
      expect(data['artworks_count'], 7);
      expect(data['avatar_url'], 'av');
      final q = adapter.callsTo('GET', ApiConstants.artworks).single;
      expect(q.queryParameters, {'mine': 'true', 'page_size': 1});
    });

    test('un error no-Dio en /artists/me/ también cae al respaldo', () async {
      adapter
        ..on('GET', ApiConstants.myProfile,
            data: {'id': 'u1', 'role': 'artista'})
        ..on('GET', ApiConstants.artistMe, data: [1, 2])
        ..on('GET', ApiConstants.artworks, data: {
          'results': [
            {'artist_slug': 'ana'}
          ]
        })
        ..on('GET', detail('ana'), data: {'slug': 'ana'});

      final data = await service.getMyProfile();

      // Sin "count": se usa la cantidad de resultados (1).
      expect(data['artworks_count'], 1);
    });

    test('sin obras busca el slug en la lista paginada de artistas', () async {
      adapter
        ..on('GET', ApiConstants.myProfile,
            data: {'id': 'u1', 'role': 'artista'})
        ..on('GET', ApiConstants.artistMe, status: 500)
        ..on('GET', ApiConstants.artworks, data: {'count': 0, 'results': []})
        ..onCall('GET', ApiConstants.artists, (req) {
          if (req.uri.queryParameters['page'] == '2') {
            return (
              status: 200,
              data: {
                'results': [
                  {'user_id': 'u1', 'slug': 'ana'}
                ],
                'next': ''
              }
            );
          }
          return (
            status: 200,
            data: {
              'results': [
                {'user_id': 'otro', 'slug': 'x'},
                'basura'
              ],
              'next': 'http://host${ApiConstants.artists}?page=2'
            }
          );
        })
        ..on('GET', detail('ana'), data: {'slug': 'ana'});

      final data = await service.getMyProfile();

      expect(data['slug'], 'ana');
      expect(data['artworks_count'], 0);
      expect(adapter.callsTo('GET', ApiConstants.artists), hasLength(2));
    });

    test('si no se encuentra ningún slug devuelve los datos del usuario',
        () async {
      adapter
        ..on('GET', ApiConstants.myProfile,
            data: {'id': 'u1', 'role': 'artista'})
        ..on('GET', ApiConstants.artistMe, status: 500)
        ..on('GET', ApiConstants.artworks, data: 'respuesta rara')
        ..on('GET', ApiConstants.artists, data: [
          {'user_id': 'otro', 'slug': 'x'}
        ]);

      final data = await service.getMyProfile();

      expect(data['id'], 'u1');
      expect(data.containsKey('slug'), isFalse);
    });

    test('un fallo en el respaldo se ignora y se devuelven los datos básicos',
        () async {
      adapter
        ..on('GET', ApiConstants.myProfile,
            data: {'id': 'u1', 'role': 'artista'})
        ..on('GET', ApiConstants.artistMe, status: 500)
        ..on('GET', ApiConstants.artworks, status: 500);

      final data = await service.getMyProfile();

      expect(data['id'], 'u1');
    });

    test('con una lista de artistas de forma inesperada no encuentra slug',
        () async {
      adapter
        ..on('GET', ApiConstants.myProfile,
            data: {'id': 'u1', 'role': 'artista'})
        ..on('GET', ApiConstants.artistMe, status: 500)
        ..on('GET', ApiConstants.artworks, data: {
          'results': [5]
        })
        ..on('GET', ApiConstants.artists, data: 'texto');

      final data = await service.getMyProfile();

      expect(data['id'], 'u1');
    });

    test('sin id de usuario no busca en la lista de artistas', () async {
      adapter
        ..on('GET', ApiConstants.myProfile, data: {'role': 'artista'})
        ..on('GET', ApiConstants.artistMe, status: 500)
        ..on('GET', ApiConstants.artworks, data: {'results': []});

      await service.getMyProfile();

      expect(adapter.callsTo('GET', ApiConstants.artists), isEmpty);
    });

    test('"results" que no es lista en la búsqueda se trata como vacío',
        () async {
      adapter
        ..on('GET', ApiConstants.myProfile,
            data: {'id': 'u1', 'role': 'artista'})
        ..on('GET', ApiConstants.artistMe, status: 500)
        ..on('GET', ApiConstants.artworks, data: {'results': []})
        ..on('GET', ApiConstants.artists, data: {'results': 'no-lista'});

      final data = await service.getMyProfile();

      expect(data['id'], 'u1');
    });
  });

  group('updateMyProfile', () {
    void stubUser(String role) {
      adapter.on('GET', ApiConstants.myProfile,
          data: {'id': 'u1', 'role': role, 'first_name': 'Ana'});
    }

    test('un comprador sin cambios solo refresca el perfil', () async {
      stubUser('comprador');

      final data = await service.updateMyProfile();

      expect(data['id'], 'u1');
      expect(adapter.callsTo('PATCH', ApiConstants.myProfile), isEmpty);
    });

    test('un comprador con nombre hace PATCH de first_name', () async {
      stubUser('comprador');
      adapter.on('PATCH', ApiConstants.myProfile, data: {});

      await service.updateMyProfile(nombreArtistico: 'Nuevo');

      final req = adapter.callsTo('PATCH', ApiConstants.myProfile).single;
      expect(req.data, {'first_name': 'Nuevo'});
    });

    test('con foto envía multipart con avatar y nombre', () async {
      stubUser('comprador');
      adapter.on('PATCH', ApiConstants.myProfile, data: {});

      await service.updateMyProfile(nombreArtistico: 'Nuevo', foto: file);

      final req = adapter.callsTo('PATCH', ApiConstants.myProfile).single;
      final form = req.data as FormData;
      expect(Map.fromEntries(form.fields), {'first_name': 'Nuevo'});
      expect(form.files.single.key, 'avatar');
      expect(form.files.single.value.filename, 'foto.png');
    });

    test('con foto y sin nombre no envía first_name', () async {
      stubUser('comprador');
      adapter.on('PATCH', ApiConstants.myProfile, data: {});

      await service.updateMyProfile(foto: file);

      final form = adapter.callsTo('PATCH', ApiConstants.myProfile).single.data
          as FormData;
      expect(form.fields, isEmpty);
    });

    test('un artista actualiza su perfil usando el slug recibido', () async {
      stubUser('artista');
      adapter
        ..on('PATCH', ApiConstants.myProfile, data: {})
        ..on('PATCH', detail('ana'), data: {})
        ..on('GET', ApiConstants.artistMe, data: {'slug': 'ana'});

      await service.updateMyProfile(
        nombreArtistico: 'Ana',
        disciplina: 'Pintura',
        biografia: 'Bio',
        ciudad: '  Pasto ',
        redesSociales: {'instagram': ' ig ', 'website': ''},
        artistId: 'ana',
      );

      final req = adapter.callsTo('PATCH', detail('ana')).single;
      expect(req.data, {
        'artistic_name': 'Ana',
        'discipline': 'Pintura',
        'bio': 'Bio',
        'city': 'Pasto',
        'instagram_url': 'ig',
        'facebook_url': '',
        'tiktok_url': '',
        'website_url': '',
      });
    });

    test('si artistId es un UUID resuelve el slug con /artists/me/', () async {
      stubUser('artista');
      adapter
        ..on('PATCH', detail('ana'), data: {})
        ..on('GET', ApiConstants.artistMe, data: {'slug': 'ana'});

      await service.updateMyProfile(disciplina: 'Danza', artistId: _uuid);

      expect(adapter.callsTo('PATCH', detail('ana')), hasLength(1));
    });

    test('si /artists/me/ no da slug lo busca en la lista', () async {
      stubUser('artista');
      adapter
        ..on('GET', ApiConstants.artistMe, data: {'slug': ''})
        ..on('GET', ApiConstants.artists, data: {
          'results': [
            {'user_id': 'u1', 'slug': 'ana'}
          ]
        })
        ..on('PATCH', detail('ana'), data: {});

      await service.updateMyProfile(biografia: 'Hola');

      expect(
          adapter.callsTo('PATCH', detail('ana')).single.data, {'bio': 'Hola'});
    });

    test('sin perfil de artista lo crea con el nombre indicado', () async {
      stubUser('artista');
      adapter
        ..on('GET', ApiConstants.artistMe, status: 404)
        ..on('GET', ApiConstants.artists, data: {'results': []})
        ..on('PATCH', ApiConstants.myProfile, data: {})
        ..on('POST', ApiConstants.artists, data: {});

      await service.updateMyProfile(
          nombreArtistico: 'Nombre Artístico', disciplina: 'Música');

      final req = adapter.callsTo('POST', ApiConstants.artists).single;
      expect(req.data, {
        'artistic_name': 'Nombre Artístico',
        'discipline': 'Música',
      });
    });

    test('sin perfil ni nombre usa first_name del usuario al crear', () async {
      stubUser('artista');
      adapter
        ..on('GET', ApiConstants.artistMe, status: 404)
        ..on('GET', ApiConstants.artists, data: {'results': []})
        ..on('POST', ApiConstants.artists, data: {});

      await service.updateMyProfile(disciplina: 'Música');

      expect(adapter.callsTo('POST', ApiConstants.artists).single.data,
          containsPair('artistic_name', 'Ana'));
    });

    test('sin perfil ni nombres usa "Artista" al crear', () async {
      adapter
        ..on('GET', ApiConstants.myProfile, data: {'role': 'artista'})
        ..on('GET', ApiConstants.artistMe, status: 404)
        ..on('POST', ApiConstants.artists, data: {});

      await service.updateMyProfile(disciplina: 'Música');

      expect(adapter.callsTo('POST', ApiConstants.artists).single.data,
          containsPair('artistic_name', 'Artista'));
    });

    test('un artista sin cambios de perfil artístico no toca /artists/',
        () async {
      stubUser('artista');
      adapter.on('GET', ApiConstants.artistMe, data: {'slug': 'ana'});

      await service.updateMyProfile();

      expect(adapter.callsTo('POST', ApiConstants.artists), isEmpty);
      expect(adapter.requests.where((r) => r.method == 'PATCH'), isEmpty);
    });
  });

  test('getProfileById consulta la ruta con el id', () async {
    adapter.on('GET', detail('ana'), data: {'slug': 'ana'});
    expect((await service.getProfileById('ana'))['slug'], 'ana');
  });

  group('getPortfolio', () {
    final path = ApiConstants.artistPortfolio.replaceAll('{id}', 'ana');

    test('acepta una lista plana', () async {
      adapter.on('GET', path, data: [
        {'id': 1}
      ]);
      expect(await service.getPortfolio('ana'), hasLength(1));
    });

    test('acepta una respuesta paginada', () async {
      adapter.on('GET', path, data: {
        'results': [
          {'id': 1},
          {'id': 2}
        ]
      });
      expect(await service.getPortfolio('ana'), hasLength(2));
    });

    test('un mapa sin "results" da lista vacía', () async {
      adapter.on('GET', path, data: {});
      expect(await service.getPortfolio('ana'), isEmpty);
    });

    test('una respuesta de otro tipo da lista vacía', () async {
      adapter.on('GET', path, data: 'x');
      expect(await service.getPortfolio('ana'), isEmpty);
    });

    test('404 da lista vacía', () async {
      adapter.on('GET', path, status: 404);
      expect(await service.getPortfolio('ana'), isEmpty);
    });

    test('otros errores se propagan', () async {
      adapter.on('GET', path, status: 500);
      await expectLater(
          service.getPortfolio('ana'), throwsA(isA<DioException>()));
    });
  });

  group('portafolio: escritura', () {
    final base = ApiConstants.artistPortfolio.replaceAll('{id}', 'ana');
    final item = ApiConstants.artistPortfolioItem
        .replaceAll('{id}', 'ana')
        .replaceAll('{item_id}', 'i1');

    test('addPortfolioItem envía multipart con media, tipo, título y descripción',
        () async {
      adapter.on('POST', base, status: 201, data: {'id': 'i9'});

      final r = await service.addPortfolioItem(
        profileId: 'ana',
        file: file,
        tipo: 'imagen',
        titulo: 'T',
        descripcion: 'D',
      );

      expect(r['id'], 'i9');
      final form = adapter.callsTo('POST', base).single.data as FormData;
      expect(Map.fromEntries(form.fields),
          {'tipo': 'imagen', 'titulo': 'T', 'descripcion': 'D'});
      expect(form.files.single.key, 'media');
    });

    test('addPortfolioItem omite título y descripción si no se dan', () async {
      adapter.on('POST', base, status: 201, data: {'id': 'i9'});

      await service.addPortfolioItem(
          profileId: 'ana', file: file, tipo: 'video');

      final form = adapter.callsTo('POST', base).single.data as FormData;
      expect(Map.fromEntries(form.fields), {'tipo': 'video'});
    });

    test('updatePortfolioItem hace PATCH con los datos', () async {
      adapter.on('PATCH', item, data: {'id': 'i1', 'orden': 2});

      final r = await service.updatePortfolioItem('ana', 'i1', {'orden': 2});

      expect(r['orden'], 2);
      expect(adapter.callsTo('PATCH', item).single.data, {'orden': 2});
    });

    test('deletePortfolioItem hace DELETE de la ruta del elemento', () async {
      adapter.on('DELETE', item, status: 204);

      await service.deletePortfolioItem('ana', 'i1');

      expect(adapter.callsTo('DELETE', item), hasLength(1));
    });
  });

  group('seguimiento', () {
    final follow = ApiConstants.artistFollow.replaceAll('{id}', 'ana');

    test('followArtist y unfollowArtist hacen POST a /follow/', () async {
      adapter.on('POST', follow, data: {'is_following': true});

      expect((await service.followArtist('ana'))['is_following'], true);
      expect((await service.unfollowArtist('ana'))['is_following'], true);
      expect(adapter.callsTo('POST', follow), hasLength(2));
    });

    test('getMyFollowing une artistas y músicos marcando su tipo', () async {
      adapter
        ..on('GET', ApiConstants.artistsFollowing, data: [
          {'slug': 'a'},
          'basura'
        ])
        ..on('GET', ApiConstants.musiciansFollowing, data: {
          'results': [
            {'slug': 'm'}
          ]
        });

      final r = await service.getMyFollowing();

      expect(r, [
        {'slug': 'a', '_tipo': 'artista'},
        {'slug': 'm', '_tipo': 'musico'},
      ]);
    });

    test('un 404 en una de las listas se toma como vacía', () async {
      adapter
        ..on('GET', ApiConstants.artistsFollowing, status: 404)
        ..on('GET', ApiConstants.musiciansFollowing, data: 'raro');

      expect(await service.getMyFollowing(), isEmpty);
    });

    test('un mapa sin "results" se toma como vacío', () async {
      adapter
        ..on('GET', ApiConstants.artistsFollowing, data: {})
        ..on('GET', ApiConstants.musiciansFollowing, data: []);

      expect(await service.getMyFollowing(), isEmpty);
    });

    test('otros errores se propagan', () async {
      adapter
        ..on('GET', ApiConstants.artistsFollowing, status: 500)
        ..on('GET', ApiConstants.musiciansFollowing, data: []);

      await expectLater(
          service.getMyFollowing(), throwsA(isA<DioException>()));
    });
  });

  test('sin Dio inyectado toma el cliente global de ApiClient', () {
    expect(ProfileService.new, returnsNormally);
  });
}
