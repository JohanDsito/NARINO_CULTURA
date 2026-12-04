import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:narino_cultura/core/network/api_client.dart';
import 'package:narino_cultura/features/payouts/data/payouts_repository.dart';
import 'package:narino_cultura/features/payouts/domain/datos_de_pago_model.dart';
import 'package:narino_cultura/features/payouts/domain/fecha_pago.dart';
import 'package:narino_cultura/features/payouts/domain/mis_pagos_model.dart';
import 'package:narino_cultura/features/payouts/domain/payout_model.dart';
import 'package:narino_cultura/features/payouts/presentation/providers/payouts_provider.dart';

import '../../support/cobd_http_adapter.dart';

const misPagos = '/api/v1/payouts/me/';
const datos = '/api/v1/artists/me/payout-account/';

final liquidacionJson = {
  'id': 'p1',
  'order_reference': 'ABCD1234',
  'artworks': ['Máscara', 'Volcán'],
  'gross_amount': '150000.00',
  'commission_percent': '10.00',
  'commission_amount': '15000.00',
  'net_amount': '135000.00',
  'status': 'PAGADA',
  'paid_at': '2026-12-01',
  'transfer_reference': 'TRF-9',
  'created_at': '2026-11-30T15:00:00Z',
};

const bancoJson = {
  'holder_name': 'Ana Pérez',
  'document_type': 'CC',
  'document_number': '1085123456',
  'method': 'BANCO',
  'bank_name': 'Bancolombia',
  'account_type': 'AHORROS',
  'account_number': '0012345678',
  'nequi_phone': '',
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
    test('una liquidación lee montos, estado y fechas', () {
      final p = PayoutModel.fromJson(liquidacionJson);
      expect(p.obras, ['Máscara', 'Volcán']);
      expect((p.referenciaOrden, p.bruto, p.comisionPorcentaje, p.comision, p.neto),
          ('ABCD1234', 150000.0, 10.0, 15000.0, 135000.0));
      expect((p.estado, p.pagadaEl, p.referenciaTransferencia), ('PAGADA', DateTime(2026, 12, 1), 'TRF-9'));
      expect(p.creadaEl!.toUtc(), DateTime.utc(2026, 11, 30, 15));
      expect((p.envio, p.motivoRetencion), (0.0, ''));
    });

    test('V-0037: una liquidación retenida dice por qué y cuánto es del envío; los totales, lo retenido', () {
      final p = PayoutModel.fromJson({
        ...liquidacionJson,
        'status': 'RETENIDA',
        'shipping_amount': '12000.00',
        'hold_reason': 'Se libera cuando se confirme la entrega.',
      });
      expect((p.estado, p.envio, p.motivoRetencion), ('RETENIDA', 12000.0, 'Se libera cuando se confirme la entrega.'));
      expect(MisPagosModel.fromJson(const {'held_total': '147000.00'}).retenido, 147000.0);
      expect(MisPagosModel.fromJson(const {}).retenido, 0.0);
    });

    test('sin datos, una liquidación queda pendiente y en cero', () {
      final p = PayoutModel.fromJson(const {});
      expect(p.obras, isEmpty);
      expect((p.id, p.neto, p.estado, p.pagadaEl, p.creadaEl), ('', 0.0, 'PENDIENTE', null, null));
    });

    test('Mis pagos dice adónde se transfiere: banco, Nequi o nada', () {
      MisPagosModel con(Object? cuenta) =>
          MisPagosModel.fromJson({'pending_total': '1.50', 'paid_total': '2', 'payout_account': cuenta, 'results': [liquidacionJson, 'x']});
      final banco = con({'method': 'BANCO', 'bank_name': 'Bancolombia', 'account': '•••• 5678', 'holder_name': 'Ana'});
      expect((banco.porPagar, banco.pagado, banco.liquidaciones.length), (1.5, 2.0, 1));
      expect(banco.destino, 'Bancolombia •••• 5678, a nombre de Ana');
      expect(con({'method': 'NEQUI', 'bank_name': '', 'account': '•••• 4567', 'holder_name': 'Ana'}).destino,
          'Nequi •••• 4567, a nombre de Ana');
      expect(con(null).destino, isNull);
      expect(MisPagosModel.fromJson(const {}).liquidaciones, isEmpty);
    });

    test('los datos de pago solo mandan los del medio elegido', () {
      final banco = DatosDePagoModel.fromJson({...bancoJson, 'nequi_phone': '3001234567'});
      expect(banco.toJson()['nequi_phone'], '');
      expect(banco.toJson()['account_number'], '0012345678');
      final nequi = DatosDePagoModel.fromJson({...bancoJson, 'method': 'NEQUI', 'nequi_phone': '3001234567'});
      expect(nequi.esNequi, isTrue);
      expect({for (final k in ['bank_name', 'account_type', 'account_number', 'nequi_phone']) k: nequi.toJson()[k]},
          {'bank_name': '', 'account_type': '', 'account_number': '', 'nequi_phone': '3001234567'});
      final vacio = DatosDePagoModel.fromJson(const {});
      expect((vacio.tipoDocumento, vacio.medio, vacio.titular), ('CC', 'BANCO', ''));
    });

    test('las fechas se escriben como en la web', () {
      expect(fechaDePago(DateTime(2026, 11, 30)), '30 de noviembre de 2026');
      expect(fechaDePago(DateTime(2027, 1, 2)), '2 de enero de 2027');
    });
  });

  group('repositorio', () {
    test('lee Mis pagos y los datos de pago, y los guarda con PUT', () async {
      http
        ..on('GET', misPagos, body: {'pending_total': '0', 'paid_total': '0', 'results': []})
        ..on('GET', datos, body: bancoJson)
        ..on('PUT', datos, body: bancoJson);
      final repo = PayoutsRepository();
      expect((await repo.getMisPagos()).liquidaciones, isEmpty);
      expect((await repo.getDatosDePago())!.banco, 'Bancolombia');
      final guardados = await repo.guardarDatosDePago(DatosDePagoModel.fromJson(bancoJson));
      expect(guardados.titular, 'Ana Pérez');
      expect((http.de('PUT', datos).single.data as Map)['method'], 'BANCO');
    });

    test('sin datos de pago (404) devuelve null; otros errores llegan con su mensaje', () async {
      http.on('GET', datos, status: 404, body: {'detail': 'Aún no registras tus datos de pago.'});
      expect(await PayoutsRepository().getDatosDePago(), isNull);
      http
        ..on('GET', datos, status: 401, body: {})
        ..on('PUT', datos, status: 400, body: {'nequi_phone': ['Escribe el celular de Nequi: 10 dígitos, empieza por 3.']});
      await expectLater(PayoutsRepository().getDatosDePago(), throwsA('Inicia sesión para continuar.'));
      await expectLater(
          PayoutsRepository().guardarDatosDePago(DatosDePagoModel.fromJson({...bancoJson, 'method': 'NEQUI'})),
          throwsA('Escribe el celular de Nequi: 10 dígitos, empieza por 3.'));
    });

    test('los providers usan el repositorio', () async {
      http
        ..on('GET', misPagos, body: {'pending_total': '5', 'paid_total': '0', 'results': []})
        ..on('GET', datos, body: bancoJson);
      final c = ProviderContainer();
      addTearDown(c.dispose);
      expect((await c.read(misPagosProvider.future)).porPagar, 5.0);
      expect((await c.read(datosDePagoProvider.future))!.medio, 'BANCO');
    });
  });
}
