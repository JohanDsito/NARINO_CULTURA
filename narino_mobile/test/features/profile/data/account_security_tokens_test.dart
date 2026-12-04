import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:narino_cultura/core/constants/api_constants.dart';
import 'package:narino_cultura/core/network/api_client.dart';
import 'package:narino_cultura/core/network/campo_invalido.dart';
import 'package:narino_cultura/core/utils/storage_utils.dart';
import 'package:narino_cultura/features/profile/data/account_security_repository.dart';

import '../../../support/cobd_http_adapter.dart';

void main() {
  late CobdHttpAdapter http;
  late AccountSecurityRepository repo;

  setUpAll(() => ApiClient.instance.init());

  setUp(() {
    FlutterSecureStorage.setMockInitialValues(
        {'jwt_access_token': 'viejo-a', 'jwt_refresh_token': 'viejo-r'});
    http = CobdHttpAdapter();
    ApiClient.instance.dio.httpClientAdapter = http;
    repo = AccountSecurityRepository();
  });

  Future<void> cambiar() => repo.changePassword(current: 'Vieja1234', nueva: 'Nueva1234');

  test('guarda los tokens nuevos que devuelve el cambio de clave', () async {
    http.on('PATCH', ApiConstants.mePassword, body: {
      'detail': 'Contraseña actualizada correctamente.',
      'access': 'nuevo-a',
      'refresh': 'nuevo-r',
    });

    await cambiar();

    expect(http.peticiones.single.data,
        {'current_password': 'Vieja1234', 'new_password': 'Nueva1234'});
    expect(await StorageUtils.getAccessToken(), 'nuevo-a');
    expect(await StorageUtils.getRefreshToken(), 'nuevo-r');
  });

  test('sin tokens en la respuesta no toca los guardados', () async {
    http.on('PATCH', ApiConstants.mePassword, body: {'detail': 'ok'});
    await cambiar();
    expect(await StorageUtils.getAccessToken(), 'viejo-a');

    http.on('PATCH', ApiConstants.mePassword, body: {'access': 'a', 'refresh': ''});
    await cambiar();
    expect(await StorageUtils.getRefreshToken(), 'viejo-r');

    http.on('PATCH', ApiConstants.mePassword, body: {'access': '', 'refresh': 'r'});
    await cambiar();
    expect(await StorageUtils.getAccessToken(), 'viejo-a');
  });

  test('una respuesta que no es un objeto tampoco rompe', () async {
    http.on('PATCH', ApiConstants.mePassword, body: 'ok');
    await cambiar();
    expect(await StorageUtils.getAccessToken(), 'viejo-a');
  });

  test('la regla de clave del servidor llega como error del campo', () async {
    http.on('PATCH', ApiConstants.mePassword, status: 400, body: {
      'new_password': ['Esta contraseña es demasiado común.']
    });
    await expectLater(
        cambiar(),
        throwsA(isA<CampoInvalido>()
            .having((e) => e.campo, 'campo', 'new_password')
            .having((e) => e.mensaje, 'mensaje',
                'Esta contraseña es demasiado común.')));
  });

  test('otro 400 (la actual no es correcta) es un mensaje general', () async {
    http.on('PATCH', ApiConstants.mePassword,
        status: 400, body: {'detail': 'La contraseña actual no es correcta.'});
    await expectLater(
        cambiar(), throwsA('La contraseña actual no es correcta.'));
  });
}
