// Las pantallas se construyen sin `const` a propósito: así la línea del constructor queda ejecutada (cobertura).
import 'dart:async';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:narino_cultura/core/network/api_client.dart';
import 'package:narino_cultura/core/providers/leer_bytes_provider.dart';
import 'package:narino_cultura/features/marketplace/data/marketplace_repository.dart';
import 'package:narino_cultura/features/marketplace/domain/order_model.dart';
import 'package:narino_cultura/features/marketplace/presentation/providers/cart_provider.dart';
import 'package:narino_cultura/features/marketplace/presentation/screens/sales_history_screen.dart';
import 'package:narino_cultura/features/shipping/data/shipping_repository.dart';
import 'package:narino_cultura/shared/widgets/design/design.dart';

import '../../support/cobd_http_adapter.dart';
import '../../support/firmas_archivo.dart';
import '../../support/profile_fake_image_picker.dart';
import 'shipping_data_test.dart' show envioJson;
import 'support/repo_falso.dart';

/// Las ventas del artista, contando cuántas veces se cargan.
class _Tienda extends MarketplaceRepository {
  List<OrderModel> ventas = [];
  int cargas = 0;

  @override
  Future<List<OrderModel>> getSalesHistory() async {
    cargas++;
    return ventas;
  }
}

OrderModel venta(Map<String, dynamic> envio, {String id = 'abcd1234-0000', String estado = 'PAGADO'}) =>
    OrderModel.fromJson({
      'id': id,
      'status': estado,
      'total_amount': '112000.00',
      'seller_amount': '90000.00',
      'created_at': '2026-12-04T15:00:00Z',
      'items': [
        {'artwork': 'w1', 'artwork_title': 'Volcán', 'price': '100000.00'},
      ],
      'shipment': {...envioJson, ...envio},
    });

void main() {
  group('datos', () {
    late CobdHttpAdapter http;
    setUpAll(() => ApiClient.instance.init());
    setUp(() {
      FlutterSecureStorage.setMockInitialValues({});
      http = CobdHttpAdapter();
      ApiClient.instance.dio.httpClientAdapter = http;
    });

    test('una venta trae su envío; está por entregar si está pagada y la entrega sigue en curso', () {
      expect(venta(const {}).envioDeLaVenta!.id, 's1');
      for (final estado in ['POR_DESPACHAR', 'ENVIADO', 'LISTO_PARA_RECOGER']) {
        expect(venta({'status': estado}).porEntregar, isTrue, reason: estado);
      }
      expect(venta({'status': 'ENTREGADO'}).porEntregar, isFalse);
      expect(venta(const {}, estado: 'PENDIENTE').porEntregar, isFalse);
      expect(OrderModel.fromJson(const {'status': 'PAGADO'}).porEntregar, isFalse);
      expect(OrderModel.fromJson(const {'shipment': null}).envioDeLaVenta, isNull);
    });

    test('marca enviada (con y sin foto), lista para recoger y confirma con el código', () async {
      for (final p in ['ship', 'ready', 'deliver']) {
        http.on('POST', '/api/v1/shipping/shipments/s1/$p/', body: envioJson);
      }
      final repo = ShippingRepository();
      await repo.marcarEnviada('s1', transportadora: 'ENVIA', guia: '014-1');
      expect(http.de('POST', '/api/v1/shipping/shipments/s1/ship/').single.data,
          {'carrier': 'ENVIA', 'tracking_number': '014-1', 'tracking_url': ''});
      await repo.marcarEnviada('s1',
          transportadora: 'OTRA', guia: 'X', enlace: 'https://a.co', foto: MultipartFile.fromBytes(firmaPng, filename: 'g.png'));
      final form = http.de('POST', '/api/v1/shipping/shipments/s1/ship/').last.data as FormData;
      expect({for (final f in form.fields) f.key: f.value}, {'carrier': 'OTRA', 'tracking_number': 'X', 'tracking_url': 'https://a.co'});
      expect(form.files.single.key, 'proof_image');
      await repo.marcarLista('s1');
      await repo.confirmarConCodigo('s1', 'K7Q2M');
      expect(http.de('POST', '/api/v1/shipping/shipments/s1/deliver/').single.data, {'code': 'K7Q2M'});
      http.on('POST', '/api/v1/shipping/shipments/s1/deliver/', status: 400, body: {'code': ['El código no coincide.']});
      await expectLater(repo.confirmarConCodigo('s1', 'MAL'), throwsA('El código no coincide.'));
    });
  });

  group('Pedidos por entregar', () {
    late RepoFalso repo;
    late _Tienda tienda;
    setUp(() {
      repo = RepoFalso();
      tienda = _Tienda();
    });

    Future<GoRouter> abrir(WidgetTester tester, List<OrderModel> ventas, {List<Override> mas = const []}) {
      tienda.ventas = ventas;
      return montar(tester, SalesHistoryScreen(key: UniqueKey()),
          overrides: [...conRepo(repo), marketplaceRepositoryProvider.overrideWithValue(tienda), ...mas]);
    }

    Finder campo(String etiqueta) => find.widgetWithText(TextFormField, etiqueta);
    Future<void> tocar(WidgetTester tester, String texto) async {
      await tester.ensureVisible(find.text(texto).last);
      await tester.tap(find.text(texto).last);
      await asentar(tester);
    }

    testWidgets('solo las pagadas con la entrega en curso, con a quién, a dónde y el plazo', (tester) async {
      await abrir(tester, [
        venta({'status': 'POR_DESPACHAR', 'carrier_display': '', 'tracking_url': ''}),
        venta({'status': 'ENTREGADO'}, id: 'b2'),
        venta(const {}, id: 'b3', estado: 'PENDIENTE'),
      ]);
      expect(find.text('Pedidos por entregar (1)'), findsOneWidget);
      expect(find.text('Orden #ABCD1234 · Volcán'), findsOneWidget);
      expect(find.text('Envío por transportadora · el comprador pagó \$12.000 de envío'), findsOneWidget);
      expect(find.text('Carmen · 3001234567'), findsOneWidget);
      expect(find.text('Carrera 6 # 12-40, Centro · Ipiales, Nariño'), findsOneWidget);
      expect(find.text('Torre 2'), findsOneWidget);
      expect(find.text('Despáchala a más tardar el 11 de diciembre.'), findsOneWidget);
      expect(find.text('Marcar como enviada'), findsOneWidget);
    });

    testWidgets('sin ventas por entregar no muestra la sección', (tester) async {
      await abrir(tester, [venta({'status': 'ENTREGADO'})]);
      expect(find.textContaining('Pedidos por entregar'), findsNothing);
    });

    testWidgets('«Marcar como enviada» valida como el backend, se cancela y avisa al guardar', (tester) async {
      await abrir(tester, [venta({'status': 'POR_DESPACHAR', 'carrier_display': ''})]);
      await tocar(tester, 'Marcar como enviada');
      await tocar(tester, 'Cancelar');
      expect(campo('Número de guía'), findsNothing);

      await tocar(tester, 'Marcar como enviada');
      await tocar(tester, 'Marcar como enviada');
      expect(find.text('Elige la transportadora.'), findsOneWidget);
      expect(find.text('Escribe el número de guía.'), findsOneWidget);
      await tester.enterText(campo('Enlace de seguimiento (opcional)'), 'envia.co/r/1');
      await asentar(tester);
      expect(find.text('Escribe un enlace que empiece por http:// o https://.'), findsOneWidget);

      await tester.tap(find.widgetWithText(DropdownButtonFormField<String>, 'Transportadora'));
      await asentar(tester);
      await tester.tap(find.text('Envía').last);
      await asentar(tester);
      await tester.enterText(campo('Número de guía'), ' 014-123 ');
      await tester.enterText(campo('Enlace de seguimiento (opcional)'), 'HTTPS://envia.co/r/1');
      await tocar(tester, 'Marcar como enviada');
      expect(repo.enviadas.single,
          {'envio': 's1', 'transportadora': 'ENVIA', 'guia': '014-123', 'enlace': 'HTTPS://envia.co/r/1', 'foto': null});
      expect(find.text('Le avisamos al comprador que su obra va en camino.'), findsOneWidget);
      expect(tienda.cargas, 2, reason: 'vuelve a cargar las ventas');
    });

    testWidgets('la foto de la guía: se revisa, se puede quitar y va con la guía', (tester) async {
      installProfileFakeImagePicker(imagePath: fotoFalsa('guia.png'));
      var bytes = archivoCon(firmaGif);
      await abrir(tester, [venta({'status': 'POR_DESPACHAR', 'carrier_display': ''})], mas: [
        leerBytesProvider.overrideWithValue((_) async => bytes),
        archivoParaSubirProvider.overrideWithValue((f) async => MultipartFile.fromBytes(bytes, filename: f.name)),
      ]);
      await tocar(tester, 'Marcar como enviada');
      // Sin elegir de dónde, no pasa nada
      await tocar(tester, 'Agregar foto');
      await tester.tapAt(const Offset(10, 10));
      await asentar(tester);
      expect(find.text('Agregar foto'), findsOneWidget);

      await tocar(tester, 'Agregar foto');
      await tocar(tester, 'Elegir de la galería');
      expect(find.text('La imagen debe ser JPEG, PNG, WebP o HEIC.'), findsOneWidget);
      bytes = archivoCon(firmaPng);
      await tocar(tester, 'Agregar foto');
      await tocar(tester, 'Elegir de la galería');
      expect(find.text('guia.png'), findsOneWidget);
      expect(find.text('La imagen debe ser JPEG, PNG, WebP o HEIC.'), findsNothing);
      await tocar(tester, 'Quitar');
      expect(find.text('guia.png'), findsNothing);
      await tocar(tester, 'Agregar foto');
      await tocar(tester, 'Elegir de la galería');

      await tester.tap(find.widgetWithText(DropdownButtonFormField<String>, 'Transportadora'));
      await asentar(tester);
      await tester.tap(find.text('4-72').last);
      await asentar(tester);
      await tester.enterText(campo('Número de guía'), 'RN123');
      await tocar(tester, 'Marcar como enviada');
      expect(repo.enviadas.single['foto'], 'guia.png');
    });

    testWidgets('salir mientras se revisa la foto no rompe nada', (tester) async {
      installProfileFakeImagePicker(imagePath: fotoFalsa('guia.png'));
      final lectura = Completer<Uint8List>();
      final router = await abrir(tester, [venta({'status': 'POR_DESPACHAR', 'carrier_display': ''})], mas: [
        leerBytesProvider.overrideWithValue((_) => lectura.future),
      ]);
      await tocar(tester, 'Marcar como enviada');
      await tocar(tester, 'Agregar foto');
      await tocar(tester, 'Elegir de la galería');
      router.pop();
      await asentar(tester);
      lectura.complete(archivoCon(firmaPng));
      await asentar(tester);
      expect(tester.takeException(), isNull);
    });

    testWidgets('si no se elige ninguna foto, queda sin foto', (tester) async {
      installProfileFakeImagePicker(imagePath: null);
      await abrir(tester, [venta({'status': 'POR_DESPACHAR', 'carrier_display': ''})]);
      await tocar(tester, 'Marcar como enviada');
      await tocar(tester, 'Agregar foto');
      await tocar(tester, 'Elegir de la galería');
      expect(find.text('Agregar foto'), findsOneWidget);
    });

    testWidgets('si el servidor rechaza la guía, lo dice y deja reintentar; dos toques marcan una vez', (tester) async {
      repo
        ..errorVendedor = 'Este envío ya no está por despachar.'
        ..puerta = Completer<void>();
      await abrir(tester, [venta({'status': 'POR_DESPACHAR', 'carrier_display': ''})]);
      await tocar(tester, 'Marcar como enviada');
      await tester.tap(find.widgetWithText(DropdownButtonFormField<String>, 'Transportadora'));
      await asentar(tester);
      await tester.tap(find.text('Otra').last);
      await asentar(tester);
      await tester.enterText(campo('Número de guía'), 'X1');
      await tester.ensureVisible(find.text('Marcar como enviada').last);
      await tester.tap(find.text('Marcar como enviada').last);
      await tester.tap(find.text('Marcar como enviada').last);
      repo.puerta!.complete();
      await asentar(tester);
      expect(find.text('Este envío ya no está por despachar.'), findsOneWidget);
      expect(find.text('Marcar como enviada'), findsOneWidget);
      expect(tienda.cargas, 1);
    });

    testWidgets('para recoger: dónde, el plazo y «Lista para recoger»; si falla, lo dice', (tester) async {
      repo.errorVendedor = 'No se pudo.';
      await abrir(tester, [
        venta({
          'method': 'RECOGER',
          'cost': '0.00',
          'status': 'POR_DESPACHAR',
          'pickup_address': 'Taller de Ana',
          'carrier_display': '',
        }),
      ]);
      expect(find.text('Recoger en persona'), findsOneWidget);
      expect(find.text('El comprador la recoge en Taller de Ana'), findsOneWidget);
      expect(find.text('Tenla lista a más tardar el 11 de diciembre.'), findsOneWidget);
      await tocar(tester, 'Marcar como «Lista para recoger»');
      expect(find.text('No se pudo.'), findsOneWidget);
      repo
        ..errorVendedor = null
        ..puerta = Completer<void>();
      await tester.tap(find.text('Marcar como «Lista para recoger»'));
      await tester.tap(find.text('Marcar como «Lista para recoger»'));
      repo.puerta!.complete();
      await asentar(tester);
      expect(repo.listas, ['s1']);
      expect(find.text('Le avisamos al comprador que puede recoger su obra.'), findsOneWidget);
      expect(tienda.cargas, 2);
    });

    testWidgets('lista para recoger: confirma con el código del comprador, en mayúsculas', (tester) async {
      repo.errorVendedor = 'El código no coincide.';
      await abrir(tester, [
        venta({'method': 'RECOGER', 'status': 'LISTO_PARA_RECOGER', 'pickup_address': 'Taller', 'carrier_display': ''}),
      ]);
      await tocar(tester, 'Confirmar entrega');
      expect(find.text('Escribe el código de entrega.'), findsOneWidget);
      await tester.enterText(find.byType(TextField).last, ' k7q2m ');
      await tocar(tester, 'Confirmar entrega');
      expect(find.text('El código no coincide.'), findsOneWidget);
      expect(find.text('Escribe el código de entrega.'), findsNothing);
      repo
        ..errorVendedor = null
        ..puerta = Completer<void>();
      await tester.tap(find.text('Confirmar entrega'));
      await tester.tap(find.text('Confirmar entrega'));
      repo.puerta!.complete();
      await asentar(tester);
      expect(repo.codigos, [('s1', 'K7Q2M')]);
      expect(find.text('Listo: registramos la entrega.'), findsOneWidget);
    });

    testWidgets('cerrada la venta (Ley 1581) ya no muestra teléfono ni dirección', (tester) async {
      await abrir(tester, [
        venta({'status': 'ENVIADO', 'recipient_phone': null}),
        venta({'method': 'RECOGER', 'status': 'LISTO_PARA_RECOGER', 'recipient_phone': null, 'carrier_display': ''},
            id: 'b2'),
      ]);
      const ley = 'Por la protección de datos personales ya no mostramos el teléfono ni la dirección de quien recibió.';
      expect(find.text('Para Carmen, Ipiales. $ley'), findsOneWidget);
      expect(find.text(ley), findsOneWidget);
      expect(find.text('Envía · guía 014-123'), findsOneWidget);
      expect(find.textContaining('3001234567'), findsNothing);
    });

    testWidgets('sin barrio, sin indicaciones y sin título de la obra', (tester) async {
      await abrir(tester, [
        OrderModel.fromJson({
          'id': 'c1',
          'status': 'PAGADO',
          'items': [{'artwork': 'w1'}],
          'shipment': {...envioJson, 'status': 'ENVIADO', 'neighborhood': null, 'instructions': null, 'address_line': null},
        }),
      ]);
      expect(find.text('Orden #C1 · Obra'), findsOneWidget);
      expect(find.text(' · Ipiales, Nariño'), findsOneWidget);
    });

    testWidgets('salir mientras se marca no rompe nada', (tester) async {
      repo.puerta = Completer<void>();
      final router = await abrir(tester, [
        venta({'method': 'RECOGER', 'status': 'POR_DESPACHAR', 'pickup_address': 'Taller', 'carrier_display': ''}),
      ]);
      await tocar(tester, 'Marcar como «Lista para recoger»');
      expect(tester.widget<NcPrimaryButton>(find.byType(NcPrimaryButton)).onPressed, isNull);
      router.pop();
      await asentar(tester);
      repo.puerta!.complete();
      await asentar(tester);
      expect(repo.listas, ['s1']);
      expect(tester.takeException(), isNull);
    });
  });
}
