import 'package:dio/dio.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:narino_cultura/core/network/api_client.dart';
import 'package:narino_cultura/core/utils/glosario.dart';
import 'package:narino_cultura/features/payouts/domain/datos_de_pago_model.dart';
import 'package:narino_cultura/features/shipping/data/shipping_repository.dart';
import 'package:narino_cultura/features/shipping/domain/envio_model.dart';
import 'package:narino_cultura/features/shipping/domain/reclamo_model.dart';

import '../../support/cobd_http_adapter.dart';
import '../../support/docs_md.dart';
import '../../support/firmas_archivo.dart';
import 'shipping_data_test.dart' show envioJson;

/// Un reclamo como lo manda el backend (`ArtistClaimSerializer` más lo del comprador).
Map<String, dynamic> reclamoJson([Map<String, dynamic> cambios = const {}]) => {
      'id': 'c1',
      'reason': 'DANADA',
      'reason_display': 'Llegó dañada',
      'description': 'El marco llegó partido',
      'photos': ['https://cdn.test/c1.jpg'],
      'status': 'ABIERTO',
      'status_display': 'Abierto',
      'return_address': '',
      'returned_at': null,
      'decided_at': null,
      'decided_by': '',
      'decision_note': '',
      'refund_method': '',
      'refund_method_display': '',
      'refunded_at': null,
      'refund_reference': '',
      'amount': '112000.00',
      'created_at': '2026-12-08T10:00:00-05:00',
      ...cambios,
    };

void main() {
  test('los textos de los reclamos son los de «Textos de los reclamos» del glosario', () {
    final doc = leerDoc('GLOSARIO.md');
    final inicio = doc.indexOf('## Textos de los reclamos');
    final fin = doc.indexOf('\n## ', inicio);
    final seccion = doc.substring(inicio, fin < 0 ? doc.length : fin);
    final textos = {
      for (final m in RegExp(r'^- `(\w+)`: «(.+)»$', multiLine: true).allMatches(seccion)) m[1]!: m[2]!,
    };
    expect(textos, TextosReclamo.todos);
  });

  group('modelos', () {
    test('un reclamo se lee con lo del comprador y lo del artista', () {
      final r = ReclamoModel.fromJson(reclamoJson({
        'needs_refund_account': true,
        'refund_account': 'Nequi •••• 4567',
        'artist_response': 'La empaqué en doble caja',
        'artist_photos': ['https://cdn.test/a.jpg'],
        'artist_responded_at': '2026-12-09T10:00:00Z',
        'returned_at': '2026-12-10T10:00:00Z',
      }));
      expect((r.id, r.motivo, r.motivoEtiqueta, r.descripcion), ('c1', 'DANADA', 'Llegó dañada', 'El marco llegó partido'));
      expect(r.fotos, ['https://cdn.test/c1.jpg']);
      expect((r.estado, r.estadoEtiqueta, r.abierto, r.monto), ('ABIERTO', 'Abierto', true, 11200000));
      expect((r.necesitaCuenta, r.cuenta), (true, 'Nequi •••• 4567'));
      expect(r.respuestaDelArtista, 'La empaqué en doble caja');
      expect(r.fotosDelArtista, ['https://cdn.test/a.jpg']);
      expect(r.respondioEl, DateTime.utc(2026, 12, 9, 10).toLocal());
      expect(r.devueltaEl, isNotNull);
    });

    test('sin datos queda abierto y vacío; un envío trae su reclamo y los motivos de hoy', () {
      final vacio = ReclamoModel.fromJson(const {});
      expect((vacio.id, vacio.motivo, vacio.estado, vacio.monto, vacio.necesitaCuenta), ('', '', 'ABIERTO', 0, false));
      expect((vacio.respondioEl, vacio.devueltaEl), (null, null));
      expect([...vacio.fotos, ...vacio.fotosDelArtista], isEmpty);

      final sin = EnvioModel.fromJson(envioJson);
      expect(sin.reclamo, isNull);
      expect(sin.motivos, isEmpty);
      final con = EnvioModel.fromJson({
        ...envioJson,
        'claim': reclamoJson({'status': 'RECHAZADO'}),
        'claim_reasons': [
          {'code': 'NO_LLEGO', 'label': 'No ha llegado'},
          {'code': null},
        ],
      });
      expect(con.reclamo!.abierto, isFalse);
      expect([for (final m in con.motivos) (m.codigo, m.etiqueta)], [('NO_LLEGO', 'No ha llegado'), ('', '')]);
    });
  });

  group('repositorio', () {
    late CobdHttpAdapter http;
    setUpAll(() => ApiClient.instance.init());
    setUp(() {
      FlutterSecureStorage.setMockInitialValues({});
      http = CobdHttpAdapter();
      ApiClient.instance.dio.httpClientAdapter = http;
    });

    const abrir = '/api/v1/shipping/shipments/s1/claim/';
    String paso(String p) => '/api/v1/shipping/claims/c1/$p/';
    final conReclamo = {...envioJson, 'status': 'EN_RECLAMO', 'claim': reclamoJson()};

    test('abre un reclamo en multipart, con cada foto como «photos»', () async {
      http.on('POST', abrir, body: conReclamo);
      final repo = ShippingRepository();
      final envio = await repo.abrirReclamo('s1', motivo: 'CANCELAR');
      expect(envio.reclamo!.id, 'c1');
      final sinFotos = http.de('POST', abrir).single.data as FormData;
      expect({for (final f in sinFotos.fields) f.key: f.value}, {'reason': 'CANCELAR', 'description': ''});
      expect(sinFotos.files, isEmpty);

      await repo.abrirReclamo('s1', motivo: 'DANADA', descripcion: 'Rota', fotos: [
        MultipartFile.fromBytes(firmaPng, filename: 'a.png'),
        MultipartFile.fromBytes(firmaPng, filename: 'b.png'),
      ]);
      final conFotos = http.de('POST', abrir).last.data as FormData;
      expect({for (final f in conFotos.fields) f.key: f.value}, {'reason': 'DANADA', 'description': 'Rota'});
      expect([for (final f in conFotos.files) (f.key, f.value.filename)], [('photos', 'a.png'), ('photos', 'b.png')]);

      http.on('POST', abrir, status: 400, body: {'detail': 'Para cancelar no hacen falta fotos.'});
      await expectLater(repo.abrirReclamo('s1', motivo: 'CANCELAR'), throwsA('Para cancelar no hacen falta fotos.'));
    });

    test('los pasos del artista y la cuenta del comprador', () async {
      for (final p in ['accept-cancel', 'artist-response', 'return-address', 'return-received', 'refund-account']) {
        http.on('POST', paso(p), body: conReclamo);
      }
      final repo = ShippingRepository();
      await repo.aceptarCancelacion('c1');
      await repo.responderReclamo('c1', respuesta: 'Va en camino');
      final version = http.de('POST', paso('artist-response')).single.data as FormData;
      expect({for (final f in version.fields) f.key: f.value}, {'response': 'Va en camino'});
      await repo.responderReclamo('c1', fotos: [MultipartFile.fromBytes(firmaPng, filename: 'g.png')]);
      final soloFoto = http.de('POST', paso('artist-response')).last.data as FormData;
      expect({for (final f in soloFoto.fields) f.key: f.value}, {'response': ''});
      expect(soloFoto.files.single.key, 'photos');
      await repo.darDireccionDeDevolucion('c1', 'Calle 10 # 5-20');
      expect(http.de('POST', paso('return-address')).single.data, {'address': 'Calle 10 # 5-20'});
      final devuelta = await repo.recibiLaDevolucion('c1');
      expect(devuelta.estado, 'EN_RECLAMO');
      await repo.enviarCuentaDelReembolso(
        'c1',
        const DatosDePagoModel(titular: 'Carmen', tipoDocumento: 'CC', numeroDocumento: '1085123456', medio: 'NEQUI',
            celularNequi: '3001234567'),
      );
      expect(http.de('POST', paso('refund-account')).single.data, {
        'holder_name': 'Carmen',
        'document_type': 'CC',
        'document_number': '1085123456',
        'method': 'NEQUI',
        'bank_name': '',
        'account_type': '',
        'account_number': '',
        'nequi_phone': '3001234567',
      });
    });
  });
}
