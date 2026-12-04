import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:narino_cultura/core/network/api_client.dart';
import 'package:narino_cultura/features/auctions/data/auctions_service.dart';

import '../support/auc_install_fake_storage.dart';
import '../support/auc_route_adapter.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late AucRouteAdapter adapter;
  final service = AuctionsService();

  setUpAll(() {
    installAucFakeStorage();
    ApiClient.instance.init();
  });

  setUp(() {
    adapter = AucRouteAdapter();
    ApiClient.instance.dio.httpClientAdapter = adapter;
  });

  Map<String, dynamic> subasta(String id, {String? titulo, String? obra}) => {
        'id': id,
        'artwork': obra ?? 'o$id',
        if (titulo != null) 'artwork_title': titulo,
      };

  group('getAuctions', () {
    test('manda page_size y filtros y no busca obras si ya vienen los datos',
        () async {
      adapter.reply('GET', '/api/v1/auctions/', 200, {
        'results': [subasta('1', titulo: 'Obra 1')],
      });

      final r = await service.getAuctions(
          estado: 'activa', mine: true, participating: true);

      expect(r, hasLength(1));
      expect(r.first['artwork_title'], 'Obra 1');
      final q = adapter.requests.single.queryParameters;
      expect(q['page_size'], 100);
      expect(q['status'], 'ACTIVA');
      expect(q['mine'], 'true');
      expect(q['participating'], 'true');
      // Solo se pidió la lista de subastas: ninguna búsqueda de obras.
      expect(adapter.requests, hasLength(1));
    });

    test('sin filtros no envía status, mine ni participating', () async {
      adapter.reply('GET', '/api/v1/auctions/', 200,
          [subasta('1', titulo: 'T')]); // respuesta como lista simple
      await service.getAuctions(estado: '');
      final q = adapter.requests.single.queryParameters;
      expect(q.containsKey('status'), isFalse);
      expect(q.containsKey('mine'), isFalse);
      expect(q.containsKey('participating'), isFalse);
    });

    test('respuesta inesperada (ni lista ni mapa) da lista vacía', () async {
      adapter.reply('GET', '/api/v1/auctions/', 200, 'nada');
      expect(await service.getAuctions(), isEmpty);
    });

    test('completa título, imagen y artista desde el catálogo (con paginación)',
        () async {
      adapter.reply('GET', '/api/v1/auctions/', 200, [
        subasta('1', obra: 'oA'),
        subasta('2', obra: 'oB'),
        subasta('3', obra: 'oC'),
      ]);
      adapter.on('GET', '/api/v1/artworks/', (o) {
        final page2 = o.uri.queryParameters['page'] == '2';
        if (page2) {
          return (
            200,
            {
              'results': [
                {
                  'id': 'oB',
                  'title': 'Obra B',
                  'main_image_url': 'https://img/b.png',
                  'artista_nombre': 'Ana Gómez',
                },
              ],
              'next': '',
            }
          );
        }
        return (
          200,
          {
            'results': [
              {
                'id': 'oA',
                'title': 'Obra A',
                'main_image_url': 'https://img/a.png',
                'artist_slug': 'maria-torres',
              },
              'basura',
            ],
            'next': 'https://api.test/api/v1/artworks/?page=2',
          }
        );
      });

      final r = await service.getAuctions();

      expect(r[0]['obra_titulo'], 'Obra A');
      expect(r[0]['imagen_url'], 'https://img/a.png');
      // Sin `artista_nombre` en la obra, el nombre sale del slug.
      expect(r[0]['artista_nombre'], 'Maria Torres');
      expect(r[1]['obra_titulo'], 'Obra B');
      expect(r[1]['artista_nombre'], 'Ana Gómez');
      // La obra oC no existe: la subasta queda tal cual.
      expect(r[2].containsKey('obra_titulo'), isFalse);
    });

    test('si no están en subasta, recorre el catálogo general', () async {
      adapter
          .reply('GET', '/api/v1/auctions/', 200, [subasta('1', obra: 'oA')]);
      adapter.on('GET', '/api/v1/artworks/', (o) {
        final soloSubasta = o.uri.queryParameters['status'] == 'EN_SUBASTA';
        return (
          200,
          {
            'results': soloSubasta
                ? <Object>[]
                : [
                    {'id': 'oA', 'title': 'Obra A', 'artist_slug': ''}
                  ],
          }
        );
      });

      final r = await service.getAuctions();

      expect(r.single['obra_titulo'], 'Obra A');
      expect(r.single['artista_nombre'], '');
      expect(adapter.requests.where((q) => q.path.contains('artworks')),
          hasLength(2));
    });

    test('un fallo del catálogo no rompe el listado', () async {
      adapter
          .reply('GET', '/api/v1/auctions/', 200, [subasta('1', obra: 'oA')]);
      adapter.reply('GET', '/api/v1/artworks/', 500);

      final r = await service.getAuctions();

      expect(r.single['id'], '1');
      expect(r.single.containsKey('obra_titulo'), isFalse);
    });

    test('subastas sin id de obra no disparan búsquedas', () async {
      adapter.reply('GET', '/api/v1/auctions/', 200, [
        {'id': '1'}
      ]);
      await service.getAuctions();
      expect(adapter.requests, hasLength(1));
    });
  });

  group('getAuctionDetail', () {
    test('agrega el historial (lista) y no abre la obra si ya hay título',
        () async {
      adapter.reply(
          'GET', '/api/v1/auctions/a1/', 200, subasta('a1', titulo: 'T'));
      adapter.reply('GET', '/api/v1/auctions/a1/bids/', 200, [
        {'amount': 5}
      ]);

      final r = await service.getAuctionDetail('a1');

      expect((r['bids'] as List), hasLength(1));
      expect(adapter.requests, hasLength(2));
      expect(adapter.requests[1].queryParameters['page_size'], 20);
    });

    test('historial paginado (mapa) y obra abierta cuando falta el título',
        () async {
      adapter.reply('GET', '/api/v1/auctions/a1/', 200, subasta('a1'));
      adapter.reply('GET', '/api/v1/auctions/a1/bids/', 200, {
        'results': [
          {'amount': 7}
        ]
      });
      adapter.reply('GET', '/api/v1/artworks/oa1/', 200, {
        'title': 'Obra detalle',
        'main_image_url': 'https://img/x.png',
        'artist_slug': 'luis-perez',
      });

      final r = await service.getAuctionDetail('a1');

      expect((r['bids'] as List).single['amount'], 7);
      expect(r['obra_titulo'], 'Obra detalle');
      expect(r['artista_nombre'], 'Luis Perez');
    });

    test('sin historial ni obra el detalle sigue con lo básico', () async {
      adapter.reply('GET', '/api/v1/auctions/a1/', 200, subasta('a1'));
      adapter.reply('GET', '/api/v1/auctions/a1/bids/', 500);
      adapter.reply('GET', '/api/v1/artworks/oa1/', 404);

      final r = await service.getAuctionDetail('a1');

      expect(r['id'], 'a1');
      expect(r.containsKey('bids'), isFalse);
      expect(r.containsKey('obra_titulo'), isFalse);
    });

    test('historial con forma rara se toma como vacío', () async {
      adapter.reply(
          'GET', '/api/v1/auctions/a1/', 200, subasta('a1', titulo: 'T'));
      adapter.reply('GET', '/api/v1/auctions/a1/bids/', 200, 'nada');
      final r = await service.getAuctionDetail('a1');
      expect(r['bids'], isEmpty);
    });

    test('subasta sin id de obra devuelve el detalle sin abrir obras',
        () async {
      adapter.reply('GET', '/api/v1/auctions/a1/', 200, {'id': 'a1'});
      adapter.reply('GET', '/api/v1/auctions/a1/bids/', 200, <Object>[]);
      final r = await service.getAuctionDetail('a1');
      expect(r['id'], 'a1');
      expect(adapter.requests, hasLength(2));
    });

    test('si falla el detalle de la subasta el error sube', () async {
      adapter.reply('GET', '/api/v1/auctions/a1/', 404, {'detail': 'x'});
      expect(service.getAuctionDetail('a1'), throwsA(isA<DioException>()));
    });
  });

  group('createAuction / bid', () {
    test('createAuction envía obra, precio y fechas inicio/fin', () async {
      adapter.reply('POST', '/api/v1/auctions/', 201, {'id': 'nueva'});
      final inicio = DateTime.utc(2026, 12, 1, 18);

      final r = await service.createAuction(
        obraId: 'o1',
        precioBase: 250000,
        duracionDias: 7,
        fechaInicio: inicio,
      );

      expect(r['id'], 'nueva');
      final body = adapter.requests.single.data as Map;
      expect(body['artwork'], 'o1');
      expect(body['base_price'], 250000);
      expect(body['starts_at'], inicio.toIso8601String());
      expect(body['ends_at'],
          inicio.add(const Duration(days: 7)).toIso8601String());
    });

    test('bid manda el monto a la ruta de la subasta', () async {
      adapter.reply('POST', '/api/v1/auctions/a1/bid/', 201, {'ok': true});

      final r = await service.bid(auctionId: 'a1', monto: 500000);

      expect(r['ok'], true);
      expect((adapter.requests.single.data as Map)['amount'], 500000);
    });
  });
  test('#508: pujasBloqueadas lee bids_blocked de la propia cuenta', () async {
    adapter.reply('GET', '/api/v1/users/me/', 200, {'id': 'u', 'bids_blocked': true});
    expect(await service.pujasBloqueadas(), isTrue);
    // Un backend sin el campo no bloquea
    adapter.reply('GET', '/api/v1/users/me/', 200, {'id': 'u'});
    expect(await service.pujasBloqueadas(), isFalse);
  });
}
