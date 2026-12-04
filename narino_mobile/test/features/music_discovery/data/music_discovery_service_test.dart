import 'package:flutter_test/flutter_test.dart';
import 'package:narino_cultura/core/constants/api_constants.dart';
import 'package:narino_cultura/core/network/api_client.dart';
import 'package:narino_cultura/features/music_discovery/data/music_discovery_service.dart';

import '../../../support/profile_fake_http_adapter.dart';
import '../../../support/profile_fake_secure_storage.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  installProfileFakeSecureStorage();

  late ProfileFakeHttpAdapter adapter;
  late MusicDiscoveryService service;
  const path = ApiConstants.musicDiscoveryRecommendations;

  setUpAll(() => ApiClient.instance.init());

  setUp(() {
    adapter = ProfileFakeHttpAdapter();
    ApiClient.instance.dio.httpClientAdapter = adapter;
    service = MusicDiscoveryService();
  });

  test('envía la consulta en el cuerpo del POST', () async {
    adapter.on('POST', path, data: []);

    await service.getRecommendations('algo andino');

    expect(adapter.callsTo('POST', path).single.data, {'query': 'algo andino'});
  });

  test('devuelve la lista plana', () async {
    adapter.on('POST', path, data: [
      {'slug': 'a'}
    ]);
    expect(await service.getRecommendations('x'), hasLength(1));
  });

  for (final clave in ['results', 'recommendations', 'data']) {
    test('devuelve la lista bajo la clave "$clave"', () async {
      adapter.on('POST', path, data: {
        clave: [
          {'slug': 'a'},
          {'slug': 'b'}
        ]
      });
      expect(await service.getRecommendations('x'), hasLength(2));
    });
  }

  test('devuelve vacío si la clave no contiene una lista', () async {
    adapter.on('POST', path, data: {'results': 'nada'});
    expect(await service.getRecommendations('x'), isEmpty);
  });

  test('devuelve vacío si la respuesta no es lista ni mapa', () async {
    adapter.on('POST', path, data: 'texto');
    expect(await service.getRecommendations('x'), isEmpty);
  });
}
