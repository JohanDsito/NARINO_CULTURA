import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:narino_cultura/core/network/api_client.dart';
import 'package:narino_cultura/features/auctions/data/auctions_repository.dart';
import 'package:narino_cultura/features/auctions/data/auctions_service.dart';

import '../../../support/cobd_http_adapter.dart';

void main() {
  late CobdHttpAdapter http;
  const ruta = '/api/v1/auctions/a1/';
  final inicio = DateTime.utc(2030, 5, 1, 18);
  final fin = DateTime.utc(2030, 5, 8, 18);

  setUpAll(() => ApiClient.instance.init());

  setUp(() {
    FlutterSecureStorage.setMockInitialValues({});
    http = CobdHttpAdapter();
    ApiClient.instance.dio.httpClientAdapter = http;
  });

  test('el servicio edita con PATCH sin tocar la obra y cancela con DELETE',
      () async {
    http
      ..on('PATCH', ruta, body: {'id': 'a1', 'status': 'PENDIENTE'})
      ..on('DELETE', ruta, status: 204, body: null);

    final r = await AuctionsService().updateAuction(
        id: 'a1', precioBase: 450000, fechaInicio: inicio, fechaFin: fin);
    await AuctionsService().deleteAuction('a1');

    expect(r['id'], 'a1');
    final body = http.de('PATCH', ruta).single.data as Map;
    expect(body, {
      'base_price': 450000,
      'starts_at': inicio.toIso8601String(),
      'ends_at': fin.toIso8601String(),
    });
    expect(body.containsKey('artwork'), isFalse);
    expect(http.de('DELETE', ruta), hasLength(1));
  });

  test('sin fechas el cuerpo es solo el precio base', () async {
    http.on('PATCH', ruta, body: {'id': 'a1'});
    await AuctionsService().updateAuction(id: 'a1', precioBase: 450000);
    expect(http.de('PATCH', ruta).single.data, {'base_price': 450000});
  });

  test('solo el fin: se manda ends_at y no starts_at', () async {
    http.on('PATCH', ruta, body: {'id': 'a1'});
    await AuctionsService()
        .updateAuction(id: 'a1', precioBase: 450000, fechaFin: fin);
    expect(http.de('PATCH', ruta).single.data,
        {'base_price': 450000, 'ends_at': fin.toIso8601String()});
  });

  test('las fechas locales viajan en UTC, con la Z', () async {
    http
      ..on('PATCH', ruta, body: {'id': 'a1'})
      ..on('POST', '/api/v1/auctions/', status: 201, body: {'id': 'a2'});
    final local = DateTime(2030, 5, 1, 18);
    await AuctionsService().updateAuction(
        id: 'a1',
        precioBase: 1,
        fechaInicio: local,
        fechaFin: local.add(const Duration(days: 7)));
    await AuctionsService().createAuction(
        obraId: 'o1', precioBase: 1, duracionDias: 7, fechaInicio: local);

    for (final body in [
      http.de('PATCH', ruta).single.data as Map,
      http.de('POST', '/api/v1/auctions/').single.data as Map,
    ]) {
      expect(body['starts_at'], local.toUtc().toIso8601String());
      expect(body['starts_at'], endsWith('Z'));
      expect(body['ends_at'], endsWith('Z'));
      expect(DateTime.parse(body['starts_at'] as String).isUtc, isTrue);
    }
  });

  test('el repositorio devuelve la subasta editada y cancela', () async {
    http
      ..on('PATCH', ruta, body: {
        'id': 'a1',
        'base_price': '450000.00',
        'status': 'PENDIENTE',
      })
      ..on('DELETE', ruta, status: 204, body: null);

    final a = await AuctionsRepository().updateAuction(
        id: 'a1', precioBase: 450000, fechaInicio: inicio, fechaFin: fin);
    await AuctionsRepository().cancelAuction('a1');

    expect(a.id, 'a1');
    expect(a.precioBase, 450000);
    expect(http.de('DELETE', ruta), hasLength(1));
  });

  test('los errores llegan como mensaje para la persona', () async {
    http
      ..on('PATCH', ruta, status: 404, body: {})
      ..on('DELETE', ruta,
          status: 400,
          body: {'detail': 'Solo se pueden modificar o eliminar subastas en estado PENDIENTE.'});

    await expectLater(
        AuctionsRepository().updateAuction(
            id: 'a1', precioBase: 1, fechaInicio: inicio, fechaFin: fin),
        throwsA('Subasta no encontrada.'));
    await expectLater(
        AuctionsRepository().cancelAuction('a1'),
        throwsA('Solo se pueden modificar o eliminar subastas en estado PENDIENTE.'));
  });
}
