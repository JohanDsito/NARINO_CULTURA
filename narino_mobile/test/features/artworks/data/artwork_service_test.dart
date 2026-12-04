import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:narino_cultura/features/artworks/data/artwork_service.dart';

import '../../../support/covb_api.dart';
import '../../../support/covb_fake_adapter.dart';

void main() {
  late CovbFakeAdapter api;
  late ArtworkService service;
  CovbRespuesta Function(RequestOptions) handler =
      (_) => (status: 200, data: <String, dynamic>{});

  setUp(() {
    handler = (_) => (status: 200, data: <String, dynamic>{});
    api = covbInstalarApi((o) => handler(o));
    service = ArtworkService();
  });

  group('enhanceWithAi', () {
    test('hace POST a ai-enhance sin regenerar la descripción por defecto',
        () async {
      handler = (_) => (
            status: 200,
            data: {'ai_description': 'Texto', 'ai_tags': ['a']}
          );
      final r = await service.enhanceWithAi('9');
      expect(r, {'ai_description': 'Texto', 'ai_tags': ['a']});
      expect(api.pedidas.single.method, 'POST');
      expect(api.pedidas.single.path, '/api/v1/artworks/9/ai-enhance/');
      expect(api.pedidas.single.data, {'regenerate_description': false});
    });

    test('una respuesta que no es un objeto devuelve un mapa vacío', () async {
      handler = (_) => (status: 200, data: 'ok');
      expect(await service.enhanceWithAi('9'), isEmpty);
    });

    test('puede pedir regenerar la descripción', () async {
      await service.enhanceWithAi('9', regenerateDescription: true);
      expect(api.pedidas.single.data, {'regenerate_description': true});
    });
  });

  group('getCatalog', () {
    test('sin filtros pide orden por fecha y página 1', () async {
      handler = (_) => (status: 200, data: {'results': [], 'count': 0});
      final r = await service.getCatalog();
      expect(r['count'], 0);
      expect(api.pedidas.single.path, '/api/v1/artworks/');
      expect(api.pedidas.single.queryParameters,
          {'ordering': '-created_at', 'page': 1});
    });

    test('envía todos los filtros al servidor y formatea el precio', () async {
      await service.getCatalog(
        search: 'barniz',
        categoria: '3',
        tecnica: '  Tamo ',
        precioMin: 1000,
        precioMax: 2500.5,
        ordenarPor: 'precio_asc',
        page: 2,
      );
      expect(api.pedidas.single.queryParameters, {
        'ordering': 'price',
        'page': 2,
        'search': 'barniz',
        'category': '3',
        'technique': 'Tamo',
        'price_min': '1000',
        'price_max': '2500.5',
      });
    });

    test('ignora búsqueda, categoría y técnica vacías', () async {
      await service.getCatalog(search: '', categoria: '', tecnica: '   ');
      expect(api.pedidas.single.queryParameters.keys,
          unorderedEquals(['ordering', 'page']));
    });

    test('traduce cada criterio de orden', () async {
      for (final par in {
        'precio_desc': '-price',
        'relevancia': '-views_count',
        'fecha': '-created_at',
        'otro': '-created_at',
      }.entries) {
        await service.getCatalog(ordenarPor: par.key);
        expect(api.pedidas.last.queryParameters['ordering'], par.value);
      }
    });
  });

  test('getDisponibles pide solo obras DISPONIBLE con el tamaño de página',
      () async {
    handler = (_) => (status: 200, data: {'results': []});
    await service.getDisponibles(pageSize: 10);
    expect(api.pedidas.single.queryParameters, {
      'status': 'DISPONIBLE',
      'ordering': '-created_at',
      'page_size': 10,
    });
  });

  test('getArtworkDetail reemplaza el id en la ruta', () async {
    handler = (_) => (status: 200, data: {'id': 7});
    final r = await service.getArtworkDetail('7');
    expect(api.pedidas.single.path, '/api/v1/artworks/7/');
    expect(r['id'], 7);
  });

  group('getCategories', () {
    test('lee la lista dentro de results', () async {
      handler = (_) => (
            status: 200,
            data: {
              'results': [
                {'id': 1}
              ]
            }
          );
      expect(await service.getCategories(), hasLength(1));
    });

    test('acepta una lista directa', () async {
      handler = (_) => (
            status: 200,
            data: [
              {'id': 1},
              {'id': 2}
            ]
          );
      expect(await service.getCategories(), hasLength(2));
    });

    test('devuelve vacío ante un formato desconocido', () async {
      handler = (_) => (status: 200, data: 'nada');
      expect(await service.getCategories(), isEmpty);
    });
  });

  group('getByArtist', () {
    test('sigue la paginación mediante next hasta agotarla', () async {
      handler = (o) {
        if (o.uri.queryParameters['page'] == '2') {
          return (
            status: 200,
            data: {
              'results': [
                {'id': 3}
              ],
              'next': null
            }
          );
        }
        return (
          status: 200,
          data: {
            'results': [
              {'id': 1},
              {'id': 2}
            ],
            'next': 'http://localhost/api/v1/artworks/?page=2',
          }
        );
      };
      final r = await service.getByArtist('ana');
      expect(r.map((e) => e['id']), [1, 2, 3]);
      expect(api.pedidas.first.queryParameters,
          {'artist': 'ana', 'page_size': 100});
      expect(api.pedidas, hasLength(2));
    });

    test('acepta una respuesta que es una lista', () async {
      handler = (_) => (
            status: 200,
            data: [
              {'id': 1},
              'basura'
            ]
          );
      final r = await service.getByArtist('ana');
      expect(r, [
        {'id': 1}
      ]);
    });

    test('un cuerpo inesperado termina sin resultados', () async {
      handler = (_) => (status: 200, data: 'texto');
      expect(await service.getByArtist('ana'), isEmpty);
    });

    test('un next vacío termina la paginación', () async {
      handler = (_) => (
            status: 200,
            data: {
              'results': [
                {'id': 1}
              ],
              'next': ''
            }
          );
      expect(await service.getByArtist('ana'), hasLength(1));
      expect(api.pedidas, hasLength(1));
    });

    test('tolera results ausente', () async {
      handler = (_) => (status: 200, data: <String, dynamic>{});
      expect(await service.getByArtist('ana'), isEmpty);
    });
  });

  test('publishArtwork hace POST multipart y devuelve el cuerpo', () async {
    handler = (_) => (status: 201, data: {'id': 9});
    final r = await service.publishArtwork(FormData.fromMap({'title': 'x'}));
    expect(r['id'], 9);
    expect(api.pedidas.single.method, 'POST');
    expect(api.pedidas.single.contentType, contains('multipart/form-data'));
  });

  test('updateArtwork hace PATCH a la ruta de la obra', () async {
    handler = (_) => (status: 200, data: {'id': 9});
    await service.updateArtwork('9', FormData.fromMap({'title': 'y'}));
    expect(api.pedidas.single.method, 'PATCH');
    expect(api.pedidas.single.path, '/api/v1/artworks/9/');
  });

  test('deleteArtwork hace DELETE a la ruta de la obra', () async {
    handler = (_) => (status: 204, data: null);
    await service.deleteArtwork('9');
    expect(api.pedidas.single.method, 'DELETE');
    expect(api.pedidas.single.path, '/api/v1/artworks/9/');
  });

  test('un error HTTP se propaga como DioException', () async {
    handler = (_) => (status: 500, data: {'detail': 'x'});
    expect(service.getArtworkDetail('1'), throwsA(isA<DioException>()));
  });
}
