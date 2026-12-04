import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:narino_cultura/core/constants/api_constants.dart';
import 'package:narino_cultura/core/network/api_client.dart';
import 'package:narino_cultura/core/network/api_error.dart';
import 'package:narino_cultura/core/network/campo_invalido.dart';
import 'package:narino_cultura/features/auth/data/auth_repository.dart';

import '../../../support/cobd_http_adapter.dart';

void main() {
  late CobdHttpAdapter http;
  late AuthRepository repo;

  setUpAll(() => ApiClient.instance.init());

  setUp(() {
    FlutterSecureStorage.setMockInitialValues({});
    http = CobdHttpAdapter();
    ApiClient.instance.dio.httpClientAdapter = http;
    repo = AuthRepository();
  });

  Future<void> confirmar() =>
      repo.confirmPasswordReset(token: 'tok123', newPassword: 'Nueva1234');

  test('envía el código y la clave nueva sin sesión', () async {
    http.on('POST', ApiConstants.passwordResetConfirm,
        body: {'detail': 'Contraseña actualizada correctamente.'});

    await confirmar();

    final o = http.peticiones.single;
    expect(o.data, {'token': 'tok123', 'new_password': 'Nueva1234'});
    expect(o.extra['__skipAuth'], isTrue);
    expect(o.extra['__skipAuthRefresh'], isTrue);
  });

  test('el mensaje del servidor sobre la clave llega como error del campo',
      () async {
    http.on('POST', ApiConstants.passwordResetConfirm, status: 400, body: {
      'new_password': ['La contraseña debe tener entre 8 y 128 caracteres.']
    });
    await expectLater(
        confirmar(),
        throwsA(isA<CampoInvalido>()
            .having((e) => e.campo, 'campo', 'new_password')
            .having((e) => e.mensaje, 'mensaje',
                'La contraseña debe tener entre 8 y 128 caracteres.')));
  });

  test('un código inválido (detail) llega como error del campo token',
      () async {
    http.on('POST', ApiConstants.passwordResetConfirm,
        status: 400, body: {'detail': 'Token inválido o expirado.'});
    await expectLater(
        confirmar(),
        throwsA(isA<CampoInvalido>()
            .having((e) => e.campo, 'campo', 'token')
            .having((e) => '$e', 'texto', 'Token inválido o expirado.')));
  });

  test('un error del campo token también llega como error del campo',
      () async {
    http.on('POST', ApiConstants.passwordResetConfirm, status: 400, body: {
      'token': ['Este campo es obligatorio.']
    });
    await expectLater(confirmar(),
        throwsA(isA<CampoInvalido>().having((e) => e.campo, 'campo', 'token')));
  });

  test('un 400 sin mensaje legible y otros errores dan el mensaje general',
      () async {
    http.on('POST', ApiConstants.passwordResetConfirm,
        status: 400, body: {'x': 1});
    await expectLater(confirmar(), throwsA('Solicitud inválida.'));

    http.on('POST', ApiConstants.passwordResetConfirm, status: 500, body: {});
    await expectLater(confirmar(), throwsA(ApiError.errorServidor));
  });
}
