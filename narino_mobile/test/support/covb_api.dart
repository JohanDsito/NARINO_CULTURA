// Inicializa `ApiClient` con un adaptador en memoria y un almacenamiento
// seguro simulado (lo exige el AuthInterceptor en cada petición).
import 'package:dio/dio.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:narino_cultura/core/network/api_client.dart';

import 'covb_fake_adapter.dart';

const _canal = MethodChannel('plugins.it_nomads.com/flutter_secure_storage');

bool _iniciado = false;

CovbFakeAdapter covbInstalarApi(CovbRespuesta Function(RequestOptions) handler) {
  TestWidgetsFlutterBinding.ensureInitialized();
  TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
      .setMockMethodCallHandler(_canal, (call) async => null);
  if (!_iniciado) {
    ApiClient.instance.init(); // `init` solo puede llamarse una vez por proceso
    _iniciado = true;
  }
  final adapter = CovbFakeAdapter(handler);
  ApiClient.instance.dio.httpClientAdapter = adapter;
  return adapter;
}
