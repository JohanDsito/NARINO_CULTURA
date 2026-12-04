import 'dart:io';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:narino_cultura/core/constants/api_constants.dart';
import 'package:narino_cultura/core/network/api_client.dart';
import 'package:narino_cultura/features/profile/data/profile_service.dart';
import 'package:narino_cultura/features/profile/domain/profile_model.dart';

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
      ApiConstants.artistDetail.replaceAll('{slug}', slug);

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

    test('#512: trae aparte el contacto y las redes de la cuenta (`_cuenta`)', () async {
      final cuenta = {
        'id': 'u1',
        'role': 'Artista',
        'last_name': 'Díaz',
        'phone': '3001234567',
        'instagram_url': 'https://instagram.com/cuenta',
        'show_public_contact': true,
      };
      adapter
        ..on('GET', ApiConstants.myProfile, data: cuenta)
        ..on('GET', ApiConstants.artistMe, data: {'slug': 'ana', 'instagram_url': 'https://instagram.com/perfil'});

      final data = await service.getMyProfile();

      // El enlace del perfil artístico no se pisa con el de la cuenta
      expect(data['instagram_url'], 'https://instagram.com/perfil');
      expect(data['_cuenta'], cuenta);
      final perfil = ProfileModel.fromJson(data);
      expect(perfil.cuenta.apellido, 'Díaz');
      expect(perfil.cuenta.telefono, '3001234567');
      expect(perfil.cuenta.enlaces['instagram'], 'https://instagram.com/cuenta');
      expect(perfil.cuenta.enlaces['youtube'], '');
      expect(perfil.cuenta.publico, isTrue);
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

    test('#512: manda el contacto de la cuenta en el mismo PATCH, en JSON o con la foto', () async {
      stubUser('gestor_cultural');
      adapter.on('PATCH', ApiConstants.myProfile, data: {});
      const cambios = {'phone': '3001234567', 'instagram_url': 'https://instagram.com/g', 'show_public_contact': true};

      await service.updateMyProfile(nombreArtistico: 'Lucía', cambiosCuenta: cambios);
      expect(adapter.callsTo('PATCH', ApiConstants.myProfile).single.data, {'first_name': 'Lucía', ...cambios});

      await service.updateMyProfile(foto: file, cambiosCuenta: cambios);
      final form = adapter.callsTo('PATCH', ApiConstants.myProfile).last.data as FormData;
      expect(Map.fromEntries(form.fields), {
        'phone': '3001234567',
        'instagram_url': 'https://instagram.com/g',
        'show_public_contact': 'true',
      });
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
        artistId: 'ana',
      );

      // V-0035: los enlaces y el teléfono son de la cuenta; el perfil artístico ya no los recibe
      final req = adapter.callsTo('PATCH', detail('ana')).single;
      expect(req.data, {
        'artistic_name': 'Ana',
        'discipline': 'Pintura',
        'bio': 'Bio',
        'city': 'Pasto',
      });
    });

    test('RF41 y RF42: manda tipo, oficios y colaboradores (sin enlace, artist_slug vacío)',
        () async {
      stubUser('artista');
      adapter
        ..on('PATCH', detail('ana'), data: {})
        ..on('GET', ApiConstants.artistMe, data: {'slug': 'ana'});

      await service.updateMyProfile(
        artistId: 'ana',
        tipoPerfil: 'TALLER',
        servicios: ['Barniz de Pasto'],
        colaboradores: const [
          ColaboradorTaller(nombre: 'Rosa', oficio: 'Tejedora', artistaSlug: 'rosa-tejidos'),
          ColaboradorTaller(nombre: 'Luis', oficio: 'Carpintero'),
        ],
      );

      expect(adapter.callsTo('PATCH', detail('ana')).single.data, {
        'profile_type': 'TALLER',
        'services': ['Barniz de Pasto'],
        'members': [
          {'name': 'Rosa', 'trade': 'Tejedora', 'artist_slug': 'rosa-tejidos'},
          {'name': 'Luis', 'trade': 'Carpintero', 'artist_slug': ''},
        ],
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

  group('seguimiento', () {
    final follow = ApiConstants.artistFollow.replaceAll('{slug}', 'ana');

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
