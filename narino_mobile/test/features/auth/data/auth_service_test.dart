import 'package:dio/dio.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:narino_cultura/core/constants/api_constants.dart';
import 'package:narino_cultura/core/network/api_client.dart';
import 'package:narino_cultura/features/auth/data/auth_service.dart';

import '../../../support/cobd_http_adapter.dart';

void main() {
  late CobdHttpAdapter http;

  setUpAll(() => ApiClient.instance.init());

  setUp(() {
    FlutterSecureStorage.setMockInitialValues({});
    http = CobdHttpAdapter();
    ApiClient.instance.dio.httpClientAdapter = http;
  });

  test('login envía correo y contraseña sin token y devuelve los tokens',
      () async {
    FlutterSecureStorage.setMockInitialValues({'jwt_access_token': 'viejo'});
    http.on('POST', ApiConstants.login, body: {'access': 'a', 'refresh': 'r'});

    final r = await AuthService().login(email: 'a@a.co', password: 'Clave123');

    expect(r, {'access': 'a', 'refresh': 'r'});
    final o = http.peticiones.single;
    expect(o.data, {'email': 'a@a.co', 'password': 'Clave123'});
    expect(o.headers.containsKey('Authorization'), isFalse);
    expect(o.extra['__skipAuth'], isTrue);
    expect(o.extra['__skipAuthRefresh'], isTrue);
  });

  test('register envía nombre, apellido, teléfono, correo, contraseña y rol',
      () async {
    http.on('POST', ApiConstants.register, status: 201, body: {'id': 1});

    final r = await AuthService().register(
        firstName: 'Ana',
        lastName: 'Pérez',
        phone: '3001234567',
        email: 'a@a.co',
        password: 'Clave123',
        role: 'ARTISTA');

    expect(r['id'], 1);
    expect(http.peticiones.single.data, {
      'first_name': 'Ana',
      'last_name': 'Pérez',
      'phone': '3001234567',
      'email': 'a@a.co',
      'password': 'Clave123',
      'role': 'ARTISTA',
      'accept_privacy_policy': true,
      'accept_terms': true,
    });
    expect(http.peticiones.single.extra['__skipAuth'], isTrue);
  });

  test('register no envía el teléfono cuando está vacío o falta', () async {
    http.on('POST', ApiConstants.register, status: 201, body: {'id': 1});

    for (final phone in <String?>[null, '']) {
      await AuthService().register(
          firstName: 'Ana',
          lastName: 'Pérez',
          phone: phone,
          email: 'a@a.co',
          password: 'Clave123',
          role: 'COMPRADOR');
    }

    for (final o in http.peticiones) {
      expect((o.data as Map).containsKey('phone'), isFalse);
    }
  });

  test('un 400 del backend se propaga como DioException', () async {
    http.on('POST', ApiConstants.login,
        status: 400, body: {'detail': 'Credenciales inválidas.'});
    expect(AuthService().login(email: 'a', password: 'b'),
        throwsA(isA<DioException>()));
  });

  test('acepta un Dio inyectado', () async {
    final propio = Dio()..httpClientAdapter = http;
    http.on('POST', ApiConstants.login, body: {'access': 'x'});
    final r = await AuthService(dio: propio).login(email: 'a', password: 'b');
    expect(r['access'], 'x');
  });
}
