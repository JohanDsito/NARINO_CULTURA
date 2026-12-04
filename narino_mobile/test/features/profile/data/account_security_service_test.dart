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
