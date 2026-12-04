import 'package:flutter_test/flutter_test.dart';
import 'package:narino_cultura/features/notifications/domain/notification_model.dart';

NotificationModel _con(Map<String, dynamic> data) =>
    NotificationModel.fromJson({'id': '1', 'data': data});

void main() {
  test('lleva al detalle de la obra', () {
    final n = _con({'artwork_id': 'o1'});
    expect(n.ruta, '/artworks/o1');
    expect(n.referenciaId, 'o1');
  });

  test('referenciaId respeta el orden subasta, evento, obra, orden', () {
    expect(_con({'order_id': 'x', 'event_id': 'e'}).referenciaId, 'e');
    expect(_con({'order_id': 'x', 'artwork_id': 'a'}).referenciaId, 'a');
    expect(_con({'order_id': 'x'}).referenciaId, 'x');
    expect(_con({}).referenciaId, isNull);
  });

  test('#508: la oferta al segundo postor lleva a la orden, que es donde se paga o se rechaza', () {
    NotificationModel aviso(String tipo, Map<String, dynamic> data) =>
        NotificationModel.fromJson({'id': '1', 'type': tipo, 'data': data});
    expect(aviso('AUCTION_SECOND_OFFER', {'auction_id': 's1', 'order_id': 'o1'}).ruta, '/marketplace/order/o1');
    // Sin orden, la subasta; los demás avisos con subasta siguen yendo a ella
    expect(aviso('AUCTION_SECOND_OFFER', {'auction_id': 's1'}).ruta, '/auctions/s1');
    expect(aviso('AUCTION_NOT_PAID', {'auction_id': 's1', 'order_id': 'o1'}).ruta, '/auctions/s1');
  });

  test('ignora el texto "null" como id', () {
    expect(_con({'auction_id': 'null'}).ruta, isNull);
  });

  test('un "payload" como mapa se usa si no hay "data"', () {
    final n = NotificationModel.fromJson({
      'id': '1',
      'payload': {'event_id': 'e9'}
    });
    expect(n.ruta, '/events/e9');
  });

  test('copyWith conserva todos los datos y cambia solo la lectura', () {
    final n = NotificationModel.fromJson({
      'id': '1',
      'type': 'EVENT_REGISTRATION',
      'title': 'T',
      'body': 'B',
      'data': {'event_id': 'e'},
    });
    final leida = n.copyWith(leida: true);
    expect(leida.leida, isTrue);
    expect(leida.id, '1');
    expect(leida.titulo, 'T');
    expect(leida.descripcion, 'B');
    expect(leida.data, {'event_id': 'e'});
    expect(n.copyWith().leida, n.leida);
  });
}
