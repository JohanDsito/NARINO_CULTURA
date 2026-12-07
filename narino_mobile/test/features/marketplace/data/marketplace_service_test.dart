import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:narino_cultura/core/network/api_client.dart';
import 'package:narino_cultura/features/marketplace/data/marketplace_service.dart';

import '../support/mkt_install_fake_storage.dart';
import '../support/mkt_route_adapter.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late MktRouteAdapter adapter;
  final service = MarketplaceService();

  setUpAll(() {
    installMktFakeStorage();
    ApiClient.instance.init();
  });

  setUp(() {
    adapter = MktRouteAdapter();
    ApiClient.instance.dio.httpClientAdapter = adapter;
  });

  const cart = '/api/v1/marketplace/cart/';
  const cartItems = '/api/v1/marketplace/cart/items/';
  const favs = '/api/v1/marketplace/favorites/';
  const orders = '/api/v1/marketplace/orders/';
  const artworks = '/api/v1/artworks/';

  group('getCart', () {
    test('completa imagen y artista con una sola consulta de la lista',
        () async {
      adapter.reply('GET', cart, 200, {
        'items': [
          {'id': 'c1', 'artwork': 'oA', 'artwork_title': 'A'},
          {'id': 'c2', 'artwork': 'oB', 'artwork_title': 'B'},
          'basura',
        ],
      });
      adapter.reply('GET', artworks, 200, {
        'results': [
          {
            'id': 'oA',
            'main_image_url': 'https://img/a.png',
            'artist_slug': 'maria-torres',
          },
          {'id': 'oB', 'artist_name': 'Ana Gómez', 'artist_slug': 'hypertitanfuzz'},
        ],
      });

      final r = await service.getCart();

      expect(r, hasLength(2));
      expect((r[0] as Map)['artista_nombre'], 'Maria Torres');
      expect((r[0] as Map)['imagen_url'], 'https://img/a.png');
      expect((r[1] as Map)['artista_nombre'], 'Ana Gómez');
      expect((r[1] as Map)['imagen_url'], '');
      // Una sola consulta al catálogo con page_size 100.
      final catalogo =
          adapter.requests.where((q) => q.uri.path == artworks).toList();
      expect(catalogo, hasLength(1));
      expect(catalogo.single.queryParameters['page_size'], 100);
    });

    test('acepta el carrito como lista y como "results"', () async {
      adapter.reply('GET', cart, 200, [
        {'id': 'c1'}
      ]);
      expect(await service.getCart(), hasLength(1));

      adapter.reply('GET', cart, 200, {
        'results': [
          {'id': 'c1'},
          {'id': 'c2'},
        ]
      });
      expect(await service.getCart(), hasLength(2));
    });

    test('forma desconocida o sin items da carrito vacío', () async {
      adapter.reply('GET', cart, 200, 'nada');
      expect(await service.getCart(), isEmpty);

      adapter.reply('GET', cart, 200, <String, Object>{});
      expect(await service.getCart(), isEmpty);
    });

    test('si el catálogo falla el carrito se muestra con datos básicos',
        () async {
      adapter.reply('GET', cart, 200, [
        {'id': 'c1', 'artwork': 'oA'}
      ]);
      adapter.reply('GET', artworks, 500);

      final r = await service.getCart();

      expect((r.single as Map).containsKey('imagen_url'), isFalse);
    });

    test('pagina el catálogo con `next` hasta encontrar todas las obras',
        () async {
      adapter.reply('GET', cart, 200, [
        {'id': 'c1', 'artwork': 'oA'},
        {'id': 'c2', 'artwork': 'oB'},
      ]);
      adapter.on('GET', artworks, (o) {
        if (o.uri.queryParameters['page'] == '2') {
          return (
            200,
            {
              'results': [
                {'id': 'oB', 'title': 'B', 'artist_slug': ''}
              ],
              'next': null,
            }
          );
        }
        return (
          200,
          {
            'results': [
              {'id': 'oA', 'title': 'A', 'artist_slug': 'x'}
            ],
            'next': 'https://api.test/api/v1/artworks/?page=2',
          }
        );
      });

      final r = await service.getCart();

      expect((r[1] as Map)['artista_nombre'], '');
      expect(adapter.requests.where((q) => q.uri.path == artworks),
          hasLength(2));
    });

    test('catálogo con respuesta rara (no mapa) no encuentra nada', () async {
      adapter.reply('GET', cart, 200, [
        {'id': 'c1', 'artwork': 'oA'}
      ]);
      adapter.reply('GET', artworks, 200, 'texto');
      final r = await service.getCart();
      expect((r.single as Map).containsKey('imagen_url'), isFalse);
    });
  });

  group('carrito: agregar, quitar y vaciar', () {
    test('addToCart envía artwork_id', () async {
      adapter.reply('POST', cartItems, 201, {});
      await service.addToCart('o1');
      expect((adapter.requests.single.data as Map)['artwork_id'], 'o1');
    });

    test('removeFromCart envía DELETE con artwork_id', () async {
      adapter.reply('DELETE', cartItems, 204);
      await service.removeFromCart('o1');
      expect(adapter.requests.single.method, 'DELETE');
      expect((adapter.requests.single.data as Map)['artwork_id'], 'o1');
    });

    test('clearCart quita cada obra y sigue aunque alguna falle', () async {
      adapter.reply('GET', cart, 200, [
        {'artwork': 'o1'},
        {'obra_id': 'o2'},
        {'id': 'sin-obra'},
        {'artwork': ''},
      ]);
      var n = 0;
      adapter.on('DELETE', cartItems, (_) => ++n == 1 ? (500, null) : (204, null));

      await service.clearCart();

      final borrados = adapter.requests
          .where((q) => q.method == 'DELETE')
          .map((q) => (q.data as Map)['artwork_id'])
          .toList();
      expect(borrados, ['o1', 'o2']);
    });
  });

  group('getFavorites', () {
    test('usa los datos que ya manda el backend, sin consultar el catálogo',
        () async {
      final fila = {
        'id': 'f1',
        'artwork': 'oA',
        'artwork_title': 'Con título',
        'artwork_price': '120000.00',
        'artwork_status': 'DISPONIBLE',
        'artwork_image_url': 'https://img/a.png',
        'artist_name': 'Luis Pérez',
      };
      adapter.reply('GET', favs, 200, [fila]);

      final r = await service.getFavorites();

      expect(r, [fila]);
      expect(adapter.requests.map((q) => q.uri.path), [favs]);
    });

    test('acepta la lista paginada ({results}) y una lista vacía', () async {
      adapter.reply('GET', favs, 200, {
        'results': [
          {'id': 'f1'}
        ]
      });
      expect(await service.getFavorites(), hasLength(1));

      adapter.reply('GET', favs, 200, <String, Object>{});
      expect(await service.getFavorites(), isEmpty);
    });
  });

  group('addFavorite / removeFavorite', () {
    test('envían artwork_id', () async {
      adapter.reply('POST', favs, 201, {});
      adapter.reply('DELETE', favs, 204);
      await service.addFavorite('o1');
      await service.removeFavorite('o1');
      expect(adapter.requests.map((q) => (q.data as Map)['artwork_id']),
          ['o1', 'o1']);
    });

    test('un 400 es idempotente (ya era favorito / no lo era)', () async {
      adapter.reply('POST', favs, 400, {'detail': 'ya existe'});
      adapter.reply('DELETE', favs, 400, {'detail': 'no existe'});
      await service.addFavorite('o1');
      await service.removeFavorite('o1');
    });

    test('otros errores sí se propagan', () async {
      adapter.reply('POST', favs, 500);
      adapter.reply('DELETE', favs, 403, {'detail': 'x'});
      await expectLater(
          service.addFavorite('o1'), throwsA(isA<DioException>()));
      await expectLater(
          service.removeFavorite('o1'), throwsA(isA<DioException>()));
    });
  });

  group('órdenes', () {
    test('createOrder hace POST al checkout con la entrega (V-0037)', () async {
      adapter.reply('POST', '/api/v1/marketplace/checkout/', 201, {'id': 'x'});
      final entrega = {'address_id': null, 'deliveries': [], 'expected_total': '1.00'};
      expect((await service.createOrder(entrega))['id'], 'x');
      expect(adapter.requests.single.data, entrega);
    });

    test('getOrders acepta lista y paginado', () async {
      adapter.reply('GET', orders, 200, [
        {'id': '1'}
      ]);
      expect(await service.getOrders(), hasLength(1));
      adapter.reply('GET', orders, 200, {
        'results': [
          {'id': '1'},
          {'id': '2'}
        ]
      });
      expect(await service.getOrders(), hasLength(2));
      adapter.reply('GET', orders, 200, <String, Object>{});
      expect(await service.getOrders(), isEmpty);
      // Hasta 100 pedidos, como la web (antes llegaban solo los 20 más recientes)
      expect(adapter.requests.last.queryParameters, {'page_size': 100});
    });

    test('getOrderDetail devuelve la orden', () async {
      adapter.reply('GET', '${orders}abc/', 200, {'id': 'abc'});
      expect((await service.getOrderDetail('abc'))['id'], 'abc');
    });

    test('si el detalle da 404 la busca en la lista (por id y por order_id)',
        () async {
      adapter.reply('GET', '${orders}abc/', 404);
      adapter.reply('GET', orders, 200, [
        {'id': 'otra'},
        {'order_id': 'abc', 'status': 'PAGADO'},
      ]);

      final r = await service.getOrderDetail('abc');

      expect(r['status'], 'PAGADO');
    });

    test('si tampoco está en la lista devuelve una orden vacía "unknown"',
        () async {
      adapter.reply('GET', '${orders}zzz/', 404);
      adapter.reply('GET', orders, 200, <Object>[]);

      final r = await service.getOrderDetail('zzz');

      expect(r, {'id': 'zzz', 'items': [], 'status': 'unknown', 'total_amount': 0});
    });

    test('otro error del detalle se propaga', () async {
      adapter.reply('GET', '${orders}abc/', 500);
      await expectLater(
          service.getOrderDetail('abc'), throwsA(isA<DioException>()));
    });

    test('initiatePayment manda order_id', () async {
      adapter.reply('POST', '/api/v1/payments/initiate/', 200, {'reference': 'r'});
      final r = await service.initiatePayment('o9');
      expect(r['reference'], 'r');
      expect((adapter.requests.single.data as Map)['order_id'], 'o9');
    });
  });

  group('getPaymentStatus normaliza el estado de la orden', () {
    const casos = {
      'PAGADO': 'completado',
      'CANCELADO': 'fallido',
      'REEMBOLSADO': 'reembolsado',
      'PENDIENTE': 'pendiente',
      'otra cosa': 'pendiente',
    };
    for (final e in casos.entries) {
      test('${e.key} -> ${e.value}', () async {
        adapter.reply('GET', orders, 200, [
          {'id': 'o1', 'status': e.key},
        ]);
        expect((await service.getPaymentStatus('o1'))['status'], e.value);
      });
    }

    test('orden inexistente cuenta como pendiente', () async {
      adapter.reply('GET', orders, 200, <Object>[]);
      expect((await service.getPaymentStatus('x'))['status'], 'pendiente');
    });

    test('orden sin status también es pendiente', () async {
      adapter.reply('GET', orders, 200, [
        {'id': 'o1'}
      ]);
      expect((await service.getPaymentStatus('o1'))['status'], 'pendiente');
    });
  });

  group('historiales', () {
    test('getPurchaseHistory usa la lista de órdenes', () async {
      adapter.reply('GET', orders, 200, [
        {'id': '1'}
      ]);
      expect(await service.getPurchaseHistory(), hasLength(1));
      // HU-24: los filtros viajan junto al tamaño de página
      await service.getPurchaseHistory(filtros: {'status': 'PAGADO', 'date_to': '2026-11-30'});
      expect(adapter.requests.last.queryParameters, {'page_size': 100, 'status': 'PAGADO', 'date_to': '2026-11-30'});
    });

    test('getSalesHistory acepta lista y paginado', () async {
      adapter.reply('GET', '/api/v1/marketplace/sales/', 200, [
        {'id': '1'}
      ]);
      expect(await service.getSalesHistory(), hasLength(1));
      adapter.reply('GET', '/api/v1/marketplace/sales/', 200, {
        'results': [
          {'id': '1'},
          {'id': '2'}
        ]
      });
      expect(await service.getSalesHistory(), hasLength(2));
      adapter.reply('GET', '/api/v1/marketplace/sales/', 200, <String, Object>{});
      expect(await service.getSalesHistory(), isEmpty);
    });
  });

  test('#508: declineOffer hace POST a la orden', () async {
    adapter.reply('POST', '/api/v1/marketplace/orders/o1/decline-offer/', 200, {'id': 'o1'});
    await service.declineOffer('o1');
    expect(adapter.requests.single.method, 'POST');
    expect(adapter.requests.single.uri.path, '/api/v1/marketplace/orders/o1/decline-offer/');
  });
}
