import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:narino_cultura/core/network/api_client.dart';
import 'package:narino_cultura/features/legal/data/aceptacion_legal_interceptor.dart';
import 'package:narino_cultura/features/legal/data/aviso_por_aceptar.dart';
import 'package:narino_cultura/features/legal/data/legal_service.dart';

/// Responde [codigo] con [cuerpo] y anota cada petición.
class _Adaptador implements HttpClientAdapter {
  int codigo = 200;
  Object? cuerpo = const {};
  final peticiones = <RequestOptions>[];

  @override
  Future<ResponseBody> fetch(RequestOptions options, Stream<Uint8List>? requestStream, Future<void>? cancelFuture) async {
    peticiones.add(options);
    return ResponseBody.fromString(jsonEncode(cuerpo), codigo, headers: {
      Headers.contentTypeHeader: [Headers.jsonContentType],
    });
  }

  @override
  void close({bool force = false}) {}
}

void main() {
  late _Adaptador adaptador;
  late Dio dio;
  late LegalService servicio;

  setUp(() {
    adaptador = _Adaptador();
    dio = Dio(BaseOptions(baseUrl: 'https://api.test'))..httpClientAdapter = adaptador;
    servicio = LegalService(dio);
  });

  test('lee las versiones vigentes y la comisión, con coma decimal', () async {
    adaptador.cuerpo = {'terms_version': '1.0', 'privacy_policy_version': '1.7', 'commission_percent': '2.5'};
    final info = await servicio.info();
    expect('${adaptador.peticiones.single.method} ${adaptador.peticiones.single.path}', 'GET /api/v1/legal/');
    expect((info.terminos, info.privacidad, info.comision, info.comisionConComa), ('1.0', '1.7', '2.5', '2,5'));
  });

  test('sin los campos quedan vacíos', () async {
    final info = await servicio.info();
    expect((info.terminos, info.privacidad, info.comision), ('', '', ''));
  });

  test('pregunta a la cuenta si le falta aceptar', () async {
    adaptador.cuerpo = {'legal_pending': true};
    expect(await servicio.pendiente(), isTrue);
    adaptador.cuerpo = {'legal_pending': false};
    expect(await servicio.pendiente(), isFalse);
    adaptador.cuerpo = const {};
    expect(await servicio.pendiente(), isFalse);
    expect(adaptador.peticiones.map((p) => '${p.method} ${p.path}').toSet(), {'GET /api/v1/users/me/'});
  });

  test('acepta los dos documentos con un POST', () async {
    await servicio.aceptar();
    final p = adaptador.peticiones.single;
    expect('${p.method} ${p.path}', 'POST /api/v1/users/me/legal/');
    expect(p.data, {'accept_privacy_policy': true, 'accept_terms': true});
  });

  test('sin Dio inyectado usa el cliente de la API, que trae el interceptor', () async {
    TestWidgetsFlutterBinding.ensureInitialized();
    FlutterSecureStorage.setMockInitialValues({});
    ApiClient.instance.init();
    final api = ApiClient.instance.dio..httpClientAdapter = adaptador;
    adaptador.cuerpo = {'legal_pending': true};
    expect(await LegalService().pendiente(), isTrue);
    expect(api.interceptors.whereType<AceptacionLegalInterceptor>(), hasLength(1));
  });

  group('el interceptor', () {
    setUp(() => dio.interceptors.add(AceptacionLegalInterceptor()));

    Future<void> responder(int codigo, Object? cuerpo) async {
      adaptador
        ..codigo = codigo
        ..cuerpo = cuerpo;
      await expectLater(dio.post('/api/v1/marketplace/checkout/'), throwsA(isA<DioException>()));
    }

    test('un 400 legal_pending avisa a la app y el error sigue su camino', () async {
      final antes = avisoPorAceptar.value;
      await responder(400, {'detail': 'x', 'code': 'legal_pending'});
      expect(avisoPorAceptar.value, antes + 1);
    });

    test('otros errores no avisan', () async {
      final antes = avisoPorAceptar.value;
      await responder(400, {'detail': 'x', 'code': 'otro'});
      await responder(400, ['legal_pending']);
      await responder(403, {'code': 'legal_pending'});
      expect(avisoPorAceptar.value, antes);
    });
  });
}
