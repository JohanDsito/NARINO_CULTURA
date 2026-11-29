import 'package:flutter_test/flutter_test.dart';
import 'package:narino_cultura/core/constants/api_constants.dart';
import 'package:narino_cultura/core/network/api_client.dart';
import 'package:narino_cultura/features/profile/data/account_security_service.dart';

import '../../../support/profile_fake_http_adapter.dart';
import '../../../support/profile_fake_secure_storage.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  installProfileFakeSecureStorage();

  late ProfileFakeHttpAdapter adapter;
  late AccountSecurityService service;

  setUpAll(() => ApiClient.instance.init());

  setUp(() {
    adapter = ProfileFakeHttpAdapter();
    ApiClient.instance.dio.httpClientAdapter = adapter;
    service = AccountSecurityService();
  });

  test('changeEmail envía new_email y password por POST', () async {
    adapter.on('POST', ApiConstants.changeEmail, data: {});

    await service.changeEmail(newEmail: 'a@b.co', password: 'secreta');

    final req = adapter.callsTo('POST', ApiConstants.changeEmail).single;
    expect(req.data, {'new_email': 'a@b.co', 'password': 'secreta'});
  });

  group('getActiveSessions', () {
    test('devuelve la lista plana', () async {
      adapter.on('GET', ApiConstants.activeSessions, data: [
        {'id': '1'},
        {'id': '2'},
      ]);
      expect(await service.getActiveSessions(), hasLength(2));
    });

    test('devuelve "results" si la respuesta es paginada', () async {
      adapter.on('GET', ApiConstants.activeSessions, data: {
        'results': [
          {'id': '1'}
        ]
      });
      expect(await service.getActiveSessions(), hasLength(1));
    });

    test('devuelve lista vacía con una forma inesperada', () async {
      adapter.on('GET', ApiConstants.activeSessions, data: {'otra': 1});
      expect(await service.getActiveSessions(), isEmpty);
    });
  });

  test('revokeSession borra la ruta con el id reemplazado', () async {
    adapter.on('DELETE', '/api/v1/auth/sessions/abc/', status: 204);

    await service.revokeSession('abc');

    expect(adapter.callsTo('DELETE', '/api/v1/auth/sessions/abc/'), hasLength(1));
  });

  test('revokeOtherSessions borra la colección de sesiones', () async {
    adapter.on('DELETE', ApiConstants.activeSessions, status: 204);

    await service.revokeOtherSessions();

    expect(adapter.callsTo('DELETE', ApiConstants.activeSessions), hasLength(1));
  });

  test('changePassword envía current_password y new_password por PATCH',
      () async {
    adapter.on('PATCH', ApiConstants.mePassword, data: {});

    await service.changePassword(current: 'vieja', nueva: 'nueva123');

    final req = adapter.callsTo('PATCH', ApiConstants.mePassword).single;
    expect(req.data,
        {'current_password': 'vieja', 'new_password': 'nueva123'});
  });

  test('deleteAccount envía la contraseña en el cuerpo del DELETE', () async {
    adapter.on('DELETE', ApiConstants.deleteAccount, status: 204);

    await service.deleteAccount(password: 'clave');

    final req = adapter.callsTo('DELETE', ApiConstants.deleteAccount).single;
    expect(req.data, {'password': 'clave'});
  });
}
