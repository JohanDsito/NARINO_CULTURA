import 'package:flutter_test/flutter_test.dart';
import 'package:narino_cultura/features/notifications/data/notifications_service.dart';

import '../../../support/covb_api.dart';

void main() {
  test('con onlyUnread pide solo las no leídas', () async {
    final api = covbInstalarApi((_) => (status: 200, data: <dynamic>[]));
    await NotificationsService().list(onlyUnread: true);
    expect(api.pedidas.single.queryParameters, {'unread': 'true'});
  });

  test('sin onlyUnread pide todas', () async {
    final api = covbInstalarApi((_) => (status: 200, data: <dynamic>[]));
    await NotificationsService().list();
    expect(api.pedidas.single.queryParameters, isEmpty);
  });
}
