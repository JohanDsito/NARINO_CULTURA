import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:narino_cultura/features/auctions/data/auction_ws_client.dart';
import 'package:web_socket_channel/web_socket_channel.dart';

import '../support/auc_install_fake_storage.dart';

class _MockChannel extends Mock implements WebSocketChannel {}

class _MockSink extends Mock implements WebSocketSink {}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late Map<String, String> storage;
  late _MockChannel channel;
  late _MockSink sink;
  late StreamController<dynamic> incoming;
  late List<Uri> uris;
  late AuctionWsClient client;

  setUp(() {
    storage = installAucFakeStorage();
    channel = _MockChannel();
    sink = _MockSink();
    incoming = StreamController<dynamic>();
    uris = [];
    when(() => channel.stream).thenAnswer((_) => incoming.stream);
    when(() => channel.sink).thenReturn(sink);
    when(() => sink.close()).thenAnswer((_) async {});
    client = AuctionWsClient(connector: (uri) {
      uris.add(uri);
      return channel;
    });
  });

  tearDown(() {
    incoming.close();
  });

  group('connect', () {
    test('conecta a la subasta indicada con el token en la URL', () async {
      storage['jwt_access_token'] = 'tok123';

      await client.connect('abc');

      expect(uris.single.path, endsWith('/ws/auctions/abc/'));
      expect(uris.single.queryParameters['token'], 'tok123');
      final recibidos = <dynamic>[];
      client.stream!.listen(recibidos.add);
      incoming.add('hola');
      await Future<void>.delayed(Duration.zero);
      expect(recibidos, ['hola']);
    });

    test('sin sesión conecta sin token', () async {
      await client.connect('abc');
      expect(uris.single.queryParameters.containsKey('token'), isFalse);
    });

    test('con token vacío tampoco lo envía', () async {
      storage['jwt_access_token'] = '';
      await client.connect('abc');
      expect(uris.single.queryParameters.containsKey('token'), isFalse);
    });

    test('reconectar cierra primero el canal anterior', () async {
      await client.connect('uno');
      await client.connect('dos');

      verify(() => sink.close()).called(1);
      expect(uris.map((u) => u.path), [
        endsWith('/uno/'),
        endsWith('/dos/'),
      ]);
    });
  });

  group('close', () {
    test('cierra el canal y deja de exponer el stream', () async {
      await client.connect('abc');
      await client.close();

      verify(() => sink.close()).called(1);
      expect(client.stream, isNull);
    });

    test('es seguro llamarlo sin haber conectado', () async {
      await client.close();
      expect(client.stream, isNull);
    });

    test('si el sink falla al cerrar, el error se traga', () async {
      when(() => sink.close()).thenThrow(StateError('ya cerrado'));
      await client.connect('abc');

      await client.close();

      expect(client.stream, isNull);
    });
  });

  group('tryDecodeMessage', () {
    test('decodifica un JSON objeto', () {
      final m = client.tryDecodeMessage('{"type":"bid_placed","amount":5}');
      expect(m, {'type': 'bid_placed', 'amount': 5});
    });

    test('devuelve null para JSON que no es objeto', () {
      expect(client.tryDecodeMessage('[1,2]'), isNull);
    });

    test('devuelve null para texto inválido', () {
      expect(client.tryDecodeMessage('{no es json'), isNull);
    });

    test('devuelve null si el mensaje no es texto', () {
      expect(client.tryDecodeMessage(42), isNull);
    });
  });

  test('el constructor por defecto no abre conexión hasta connect', () async {
    final real = AuctionWsClient();
    expect(real.stream, isNull);
    await real.close();
  });
}
