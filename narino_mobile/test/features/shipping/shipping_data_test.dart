import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:narino_cultura/core/network/api_client.dart';
import 'package:narino_cultura/core/utils/centavos.dart';
import 'package:narino_cultura/core/utils/glosario.dart';
import 'package:narino_cultura/features/marketplace/domain/order_model.dart';
import 'package:narino_cultura/features/payouts/domain/fecha_pago.dart';
import 'package:narino_cultura/features/shipping/data/shipping_repository.dart';
import 'package:narino_cultura/features/shipping/domain/cotizacion_model.dart';
import 'package:narino_cultura/features/shipping/domain/direccion_model.dart';
import 'package:narino_cultura/features/shipping/domain/divipola_model.dart';
import 'package:narino_cultura/features/shipping/domain/envio_model.dart';
import 'package:narino_cultura/features/shipping/domain/grupo_cotizacion.dart';
import 'package:narino_cultura/features/shipping/presentation/providers/shipping_provider.dart';

import '../../support/cobd_http_adapter.dart';
import '../../support/docs_md.dart';

const divipolaJson = {
  'source': 'DANE',
  'departments': [
    {
      'code': '52',
      'name': 'Nariño',
      'municipalities': [
        {'code': '52001', 'name': 'Pasto'},
        {'code': '52356', 'name': 'Ipiales'},
      ],
    },
    {
      'code': '76',
      'name': 'Valle del Cauca',
      'municipalities': [
        {'code': '76001', 'name': 'Cali'},
      ],
    },
  ],
};

const direccionJson = {
  'id': 'd1',
  'recipient_name': 'Carlos Díaz',
  'recipient_phone': '3001234567',
  'municipality': '52001',
  'place': {'code': '52001', 'name': 'Pasto', 'department_code': '52', 'department_name': 'Nariño'},
  'address_line': 'Calle 18 # 25-30',
  'neighborhood': 'Centro',
  'instructions': 'Timbre 2',
  'is_default': true,
};

Map<String, dynamic> grupoJson({
  String artista = 'ar1',
  bool envio = true,
  String? costoEnvio = '12000.00',
  String? seleccion,
  bool prueba = false,
}) =>
    {
      'artist_id': artista,
      'artist_name': 'Ana',
      'items': [
        {'artwork_id': 'w1', 'title': 'Volcán', 'price': '100000.00'},
      ],
      'subtotal': '100000.00',
      'dispatch_days': 3,
      'options': [
        {'method': 'ENVIO', 'available': envio, 'cost': envio ? costoEnvio : null, 'zone': envio ? 'LOCAL' : '',
          'reason': envio ? '' : 'Elige una dirección para ver el envío.'},
        {'method': 'RECOGER', 'available': true, 'cost': '0.00', 'zone': '', 'reason': ''},
      ],
      'selected': seleccion,
      'pilot_test': prueba,
    };

const envioJson = {
  'id': 's1',
  'artist_name': 'Ana',
  'method': 'ENVIO',
  'cost': '12000.00',
  'recipient_name': 'Carmen',
  'recipient_phone': '3001234567',
  'municipality_name': 'Ipiales',
  'department_name': 'Nariño',
  'address_line': 'Carrera 6 # 12-40',
  'neighborhood': 'Centro',
  'instructions': 'Torre 2',
  'pickup_address': null,
  'pickup_schedule': null,
  'pickup_code': '',
  'dispatch_days': 3,
  'dispatch_due_date': '2026-12-11',
  'status': 'ENVIADO',
  'carrier_display': 'Envía',
  'tracking_number': '014-123',
  'tracking_url': 'https://envia.co/r/1',
  'proof_image_url': '',
  'delivery_confirmed_by': '',
  'shipped_at': '2026-12-08T15:00:00Z',
  'delivered_at': null,
};

void main() {
  late CobdHttpAdapter http;

  setUpAll(() => ApiClient.instance.init());

  setUp(() {
    FlutterSecureStorage.setMockInitialValues({});
    http = CobdHttpAdapter();
    ApiClient.instance.dio.httpClientAdapter = http;
  });

  group('modelos', () {
    test('la DIVIPOLA encuentra el departamento de un municipio', () {
      final d = DivipolaModel.fromJson(divipolaJson);
      expect(d.departamentos.map((x) => x.nombre), ['Nariño', 'Valle del Cauca']);
      expect(d.departamentos.first.municipios.last.nombre, 'Ipiales');
      expect(d.departamentoDe('76001')!.nombre, 'Valle del Cauca');
      expect(d.departamentoDe('99001'), isNull);
      expect(d.departamentoDe(''), isNull);
      expect(DivipolaModel.fromJson(const {}).departamentos, isEmpty);
      expect(DivipolaModel.fromJson(const {'departments': [{'code': '05', 'name': 'Antioquia'}]})
          .departamentos.single.municipios, isEmpty);
    });

    test('una dirección se lee, se resume y se manda como la espera el backend', () {
      final d = DireccionModel.fromJson(direccionJson);
      expect((d.id, d.destinatario, d.principal, d.lugar), ('d1', 'Carlos Díaz', true, 'Pasto, Nariño'));
      expect(d.resumen, 'Calle 18 # 25-30, Centro · Pasto, Nariño');
      expect(d.toJson(), {
        'recipient_name': 'Carlos Díaz',
        'recipient_phone': '3001234567',
        'municipality': '52001',
        'address_line': 'Calle 18 # 25-30',
        'neighborhood': 'Centro',
        'instructions': 'Timbre 2',
        'is_default': true,
      });
      // Un municipio que salió de la DIVIPOLA se sigue mostrando, con su código
      final sinLugar = DireccionModel.fromJson({...direccionJson, 'place': null, 'neighborhood': ''});
      expect(sinLugar.resumen, 'Calle 18 # 25-30 · 52001');
      final vacia = DireccionModel.fromJson(const {});
      expect((vacia.id, vacia.municipio, vacia.principal), ('', '', false));
    });

    test('centavos y decimales sin errores de redondeo', () {
      expect(centavos('12345.67'), 1234567);
      expect(centavos('8000'), 800000);
      expect(centavos('0.5'), 50);
      expect(centavos(null), 0);
      expect(centavos('x'), 0);
      expect(decimalDe(25800050), '258000.50');
      expect(decimalDe(5), '0.05');
      expect(copDe(25800050), r'$258.000');
    });

    test('la cotización elige sola la única forma disponible y suma en centavos', () {
      final c = CotizacionModel.fromJson({
        'groups': [grupoJson(), grupoJson(artista: 'ar2', envio: false)],
      });
      final ana = c.grupos.first;
      expect((ana.artista, ana.subtotal, ana.diasDespacho, ana.obras.single.titulo), ('Ana', 10000000, 3, 'Volcán'));
      expect(ana.opciones.first.zona, 'LOCAL');
      expect(c.grupos.last.opciones.first.motivo, 'Elige una dirección para ver el envío.');
      // ar1 tiene dos formas: falta elegir; ar2 solo puede recoger
      expect(c.totales({}), isNull);
      expect(c.entregas({}), isNull);
      expect(c.conEnvio({}), isFalse);
      expect(c.grupos.last.eleccion({})!.metodo, 'RECOGER');
      final elecciones = {'ar1': 'ENVIO'};
      expect(c.totales(elecciones), (obras: 20000000, envio: 1200000, total: 21200000));
      expect(c.entregas(elecciones), [
        {'artist_id': 'ar1', 'method': 'ENVIO'},
        {'artist_id': 'ar2', 'method': 'RECOGER'},
      ]);
      expect(c.conEnvio(elecciones), isTrue);
      // Una elección que ya no está disponible no cuenta
      expect(c.grupos.last.eleccion({'ar2': 'ENVIO'})!.metodo, 'RECOGER');
      expect(CotizacionModel.fromJson(const {}).grupos, isEmpty);
      final vacio = GrupoCotizacion.fromJson(const {});
      expect((vacio.opciones.length, vacio.obras.length, vacio.elegida), (0, 0, null));
      final conEntrega = GrupoCotizacion.fromJson(grupoJson(seleccion: 'RECOGER'));
      expect(conEntrega.elegida, 'RECOGER');
      // La orden propone la que ya tiene; lo que elija la persona manda
      expect(conEntrega.eleccion({})!.metodo, 'RECOGER');
      expect(conEntrega.eleccion({'ar1': 'ENVIO'})!.metodo, 'ENVIO');
    });

    test('solo de prueba: si todos los grupos son obras de prueba del piloto, y nunca sin grupos', () {
      CotizacionModel de(List<Map<String, dynamic>> grupos) => CotizacionModel.fromJson({'groups': grupos});
      expect(GrupoCotizacion.fromJson(grupoJson(prueba: true)).dePrueba, isTrue);
      expect(GrupoCotizacion.fromJson(const {}).dePrueba, isFalse);
      expect(de([]).soloDePrueba, isFalse);
      expect(de([grupoJson(prueba: true)]).soloDePrueba, isTrue);
      expect(de([grupoJson(prueba: true), grupoJson(artista: 'ar2')]).soloDePrueba, isFalse);
    });

    test('un envío se lee como lo ve el comprador', () {
      final e = EnvioModel.fromJson(envioJson);
      expect((e.artista, e.esRecoger, e.costo, e.lugar), ('Ana', false, 1200000, 'Ipiales, Nariño'));
      expect((e.transportadora, e.guia, e.despacharAntesDe), ('Envía', '014-123', DateTime(2026, 12, 11)));
      expect(e.enviadoEl!.toUtc(), DateTime.utc(2026, 12, 8, 15));
      expect(e.entregadoEl, isNull);
      final vacio = EnvioModel.fromJson(const {});
      expect((vacio.metodo, vacio.estado, vacio.costo, vacio.lugar, vacio.telefono), ('ENVIO', 'POR_DESPACHAR', 0, '', null));
    });

    test('la orden trae sus envíos y lo que cuesta el envío', () {
      final o = OrderModel.fromJson({'id': 'o1', 'shipments': [envioJson, {...envioJson, 'cost': '3000.00'}]});
      expect(o.envios.length, 2);
      expect(o.costoEnvio, 15000);
      expect(OrderModel.fromJson(const {'id': 'o2'}).envios, isEmpty);
    });

    test('los textos de la entrega', () {
      expect(TextosEntrega.metodo('RECOGER'), 'Recoger en persona');
      expect(TextosEntrega.metodo('ENVIO'), 'Envío por transportadora');
      expect([for (final z in ['LOCAL', 'DEPARTAMENTO', 'NACIONAL']) TextosEntrega.zona(z)],
          ['Mismo municipio del artista', 'Resto del departamento', 'Resto de Colombia']);
      expect(Glosario.envioEtiqueta('LISTO_PARA_RECOGER'), 'Listo para recoger');
      expect(Glosario.envioEtiqueta('NUEVO'), 'NUEVO');
      expect(diaYMes(DateTime(2026, 12, 11)), '11 de diciembre');
    });

    test('los textos de la entrega son los de «Textos de la entrega» del glosario', () {
      final doc = leerDoc('GLOSARIO.md');
      final inicio = doc.indexOf('## Textos de la entrega');
      final seccion = doc.substring(inicio, doc.indexOf('\n## ', inicio));
      final textos = {
        for (final m in RegExp(r'^- `(\w+)`: «(.+)»$', multiLine: true).allMatches(seccion)) m[1]!: m[2]!,
      };
      expect(textos, TextosEntrega.todos);
    });

    test('las zonas de envío son las de «Zonas de envío» del glosario', () {
      final doc = leerDoc('GLOSARIO.md');
      final inicio = doc.indexOf('## Zonas de envío');
      final seccion = doc.substring(inicio, doc.indexOf('\n## ', inicio));
      final zonas = {
        for (final m in RegExp(r'^- `(\w+)`: «(.+)»$', multiLine: true).allMatches(seccion)) m[1]!: m[2]!,
      };
      expect(zonas, {for (final z in ['LOCAL', 'DEPARTAMENTO', 'NACIONAL']) z: TextosEntrega.zona(z)});
    });

    test('el total que cambió se explica con el nuevo', () {
      expect(const TotalCambiado(2580000).toString(), r'El total cambió a $25.800.');
    });
  });

  group('repositorio', () {
    const direcciones = '/api/v1/shipping/addresses/';

    test('lee la DIVIPOLA y las direcciones; crea, cambia, hace principal y borra', () async {
      http
        ..on('GET', '/api/v1/shipping/divipola/', body: divipolaJson)
        ..on('GET', direcciones, body: [direccionJson])
        ..on('POST', direcciones, status: 201, body: direccionJson)
        ..on('PATCH', '${direcciones}d1/', body: direccionJson)
        ..on('DELETE', '${direcciones}d1/', status: 204);
      final repo = ShippingRepository();
      expect((await repo.getDivipola()).departamentos.length, 2);
      expect((await repo.getDirecciones()).single.destinatario, 'Carlos Díaz');
      final nueva = DireccionModel.fromJson({...direccionJson, 'id': ''});
      expect((await repo.guardarDireccion(nueva)).id, 'd1');
      expect((http.de('POST', direcciones).single.data as Map)['recipient_name'], 'Carlos Díaz');
      await repo.guardarDireccion(DireccionModel.fromJson(direccionJson));
      await repo.hacerPrincipal('d1');
      expect(http.de('PATCH', '${direcciones}d1/').last.data, {'is_default': true});
      await repo.borrarDireccion('d1');
      expect(http.de('DELETE', '${direcciones}d1/'), hasLength(1));
    });

    test('cotiza el carrito y la orden, fija la entrega y confirma «Recibí mi obra»', () async {
      http
        ..on('POST', '/api/v1/marketplace/quote/', body: {'groups': [grupoJson()]})
        ..on('POST', '/api/v1/marketplace/orders/o1/quote/', body: {'groups': [grupoJson()]})
        ..on('PUT', '/api/v1/marketplace/orders/o1/delivery/', body: {'id': 'o1', 'shipments': [envioJson]})
        ..on('POST', '/api/v1/shipping/shipments/s1/received/', body: {...envioJson, 'status': 'ENTREGADO'});
      final repo = ShippingRepository();
      expect((await repo.cotizarCarrito('d1')).grupos.single.artista, 'Ana');
      expect(http.de('POST', '/api/v1/marketplace/quote/').single.data, {'address_id': 'd1'});
      expect((await repo.cotizarOrden('o1', null)).grupos, hasLength(1));
      expect(http.de('POST', '/api/v1/marketplace/orders/o1/quote/').single.data, {'address_id': null});
      final orden = await repo.fijarEntrega('o1', direccionId: 'd1', entregas: [
        {'artist_id': 'ar1', 'method': 'ENVIO'},
      ], total: 11200000);
      expect(orden.envios.single.id, 's1');
      expect(http.de('PUT', '/api/v1/marketplace/orders/o1/delivery/').single.data, {
        'address_id': 'd1',
        'deliveries': [
          {'artist_id': 'ar1', 'method': 'ENVIO'},
        ],
        'expected_total': '112000.00',
      });
      expect((await repo.recibiMiObra('s1')).estado, 'ENTREGADO');
    });

    test('un 409 con el total nuevo es TotalCambiado; otro error, su mensaje', () async {
      http
        ..on('PUT', '/api/v1/marketplace/orders/o1/delivery/', status: 409, body: {'detail': 'x', 'total': '310000.00'})
        ..on('PUT', '/api/v1/marketplace/orders/o2/delivery/', status: 409, body: {'detail': 'Ya iniciaste el pago de esta orden.'})
        ..on('GET', direcciones, status: 401, body: {});
      final repo = ShippingRepository();
      await expectLater(repo.fijarEntrega('o1', direccionId: null, entregas: const [], total: 0),
          throwsA(isA<TotalCambiado>().having((e) => e.total, 'total', 31000000)));
      await expectLater(repo.fijarEntrega('o2', direccionId: null, entregas: const [], total: 0),
          throwsA('Ya iniciaste el pago de esta orden.'));
      await expectLater(repo.getDirecciones(), throwsA('Inicia sesión para continuar.'));
    });

    test('los providers usan el repositorio', () async {
      http
        ..on('GET', direcciones, body: [direccionJson])
        ..on('GET', '/api/v1/shipping/divipola/', body: divipolaJson);
      final c = ProviderContainer();
      addTearDown(c.dispose);
      expect((await c.read(direccionesProvider.future)).single.id, 'd1');
      expect((await c.read(divipolaProvider.future)).departamentos, hasLength(2));
    });
  });
}
