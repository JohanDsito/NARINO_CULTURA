import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:narino_cultura/core/network/api_client.dart';
import 'package:narino_cultura/core/providers/user_role_provider.dart';

import '../../support/cobd_http_adapter.dart';

String _jwt(Map<String, dynamic> payload) {
  String b64(String s) => base64Url.encode(utf8.encode(s)).replaceAll('=', '');
  return '${b64('{"alg":"none"}')}.${b64(jsonEncode(payload))}.firma';
}

void main() {
  late CobdHttpAdapter http;
  late ProviderContainer container;

  setUpAll(() => ApiClient.instance.init());

  void sesion(String? token) {
    FlutterSecureStorage.setMockInitialValues(
        token == null ? {} : {'jwt_access_token': token});
  }

  setUp(() {
    http = CobdHttpAdapter();
    ApiClient.instance.dio.httpClientAdapter = http;
    container = ProviderContainer();
    addTearDown(container.dispose);
  });

  group('normalizeRole', () {
    test('traduce los roles del backend a los de la app', () {
      expect(normalizeRole('ADMINISTRADOR'), 'admin');
      expect(normalizeRole('administrator'), 'admin');
      expect(normalizeRole('GESTOR_CULTURAL'), 'gestor');
      expect(normalizeRole('gestor cultural'), 'gestor');
      expect(normalizeRole(' ARTISTA '), 'artista');
      expect(normalizeRole('COMPRADOR'), 'comprador');
    });

    test('vacío o nulo es null', () {
      expect(normalizeRole(null), isNull);
      expect(normalizeRole('  '), isNull);
    });
  });

  group('currentUserClaimsProvider', () {
    test('sin sesión no hay rol ni id y no se llama a la red', () async {
      sesion(null);
      final c = await container.read(currentUserClaimsProvider.future);
      expect(c.role, isNull);
      expect(c.userId, isNull);
      expect(http.peticiones, isEmpty);
    });

    test('un token vacío cuenta como sin sesión', () async {
      sesion('');
      final c = await container.read(currentUserClaimsProvider.future);
      expect(c.role, isNull);
    });

    test('lee rol e id del token sin consultar al servidor', () async {
      sesion(_jwt({'rol': 'GESTOR_CULTURAL', 'user_id': 'u-1'}));
      final c = await container.read(currentUserClaimsProvider.future);
      expect(c.role, 'gestor');
      expect(c.userId, 'u-1');
      expect(http.peticiones, isEmpty);
    });

    test('acepta los nombres alternativos de los campos', () async {
      sesion(_jwt({'user_role': 'ARTISTA', 'sub': 'abc'}));
      final c = await container.read(currentUserClaimsProvider.future);
      expect(c.role, 'artista');
      expect(c.userId, 'abc');
    });

    test('reconoce también userRole y userId', () async {
      sesion(_jwt({'userRole': 'COMPRADOR', 'userId': 'u-3'}));
      final c = await container.read(currentUserClaimsProvider.future);
      expect(c.role, 'comprador');
      expect(c.userId, 'u-3');
    });

    test('si el token no trae id, lo completa con /users/me/', () async {
      sesion(_jwt({'role': 'ARTISTA'}));
      http.on('GET', '/api/v1/users/me/', body: {'id': 'u-9', 'role': 'ADMIN'});
      final c = await container.read(currentUserClaimsProvider.future);
      expect(c.role, 'artista'); // lo del token manda
      expect(c.userId, 'u-9');
    });

    test('si el token no sirve, el rol y el id vienen de /users/me/', () async {
      sesion('no.es.jwt');
      http.on('GET', '/api/v1/users/me/',
          body: {'user_id': 7, 'rol': 'COMPRADOR'});
      final c = await container.read(currentUserClaimsProvider.future);
      expect(c.role, 'comprador');
      expect(c.userId, '7');
    });

    test('un token con menos de dos partes se ignora', () async {
      sesion('solo');
      http.on('GET', '/api/v1/users/me/', body: {'id': 'x', 'role': 'ARTISTA'});
      final c = await container.read(currentUserClaimsProvider.future);
      expect(c.role, 'artista');
    });

    test('un id "null" o vacío del token no cuenta', () async {
      sesion(_jwt({'rol': 'ARTISTA', 'user_id': 'null'}));
      http.on('GET', '/api/v1/users/me/', body: {'id': 'real'});
      final c = await container.read(currentUserClaimsProvider.future);
      expect(c.userId, 'real');
    });

    test('si /users/me/ falla, queda lo poco que trae el token', () async {
      sesion(_jwt({'rol': 'ARTISTA'}));
      http.on('GET', '/api/v1/users/me/', status: 500, body: {});
      final c = await container.read(currentUserClaimsProvider.future);
      expect(c.role, 'artista');
      expect(c.userId, isNull);
    });

    test('si /users/me/ no devuelve un objeto, se ignora', () async {
      sesion('malo');
      http.on('GET', '/api/v1/users/me/', body: [1, 2]);
      final c = await container.read(currentUserClaimsProvider.future);
      expect(c.role, isNull);
    });

    test('un error de conexión no rompe', () async {
      sesion('malo');
      http.onCall('GET', '/api/v1/users/me/', (o) {
        throw DioException(
            requestOptions: o, type: DioExceptionType.connectionError);
      });
      final c = await container.read(currentUserClaimsProvider.future);
      expect(c.role, isNull);
    });
  });

  group('providers derivados', () {
    test('rol, id y administrador salen de las claims', () async {
      sesion(_jwt({'rol': 'ADMINISTRADOR', 'user_id': 'u-1'}));
      expect(await container.read(currentUserRoleProvider.future), 'admin');
      expect(await container.read(currentUserIdProvider.future), 'u-1');
      expect(await container.read(isAdminProvider.future), isTrue);
    });

    test('un artista no es administrador', () async {
      sesion(_jwt({'rol': 'ARTISTA', 'user_id': 'u-1'}));
      expect(await container.read(isAdminProvider.future), isFalse);
    });
  });
}
