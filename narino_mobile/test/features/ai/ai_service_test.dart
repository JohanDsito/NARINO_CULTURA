import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:narino_cultura/features/ai/data/ai_service.dart';

import '../../support/covb_api.dart';
import '../../support/covb_fake_adapter.dart';

void main() {
  late CovbFakeAdapter api;
  late AiService ai;
  CovbRespuesta Function(RequestOptions) handler =
      (_) => (status: 200, data: <String, dynamic>{});

  setUp(() {
    handler = (_) => (status: 200, data: <String, dynamic>{});
    api = covbInstalarApi((o) => handler(o));
    ai = AiService();
  });

  group('chat', () {
    test('manda el mensaje y el historial con roles user/model', () async {
      handler = (_) => (status: 200, data: {'reply': '  Hola  '});
      final r = await ai.chat(mensaje: 'Hola', history: const [
        {'role': 'user', 'text': 'a'},
        {'role': 'assistant', 'text': 'b'},
        {'role': 'model'},
      ]);
      expect(r, 'Hola');
      expect(api.pedidas.single.path, '/api/v1/chat/');
      expect(api.pedidas.single.data, {
        'message': 'Hola',
        'history': [
          {'role': 'user', 'text': 'a'},
          {'role': 'model', 'text': 'b'},
          {'role': 'model', 'text': ''},
        ],
      });
    });

    test('una respuesta sin reply es un error de formato', () async {
      for (final data in <Object?>[
        {'reply': '   '},
        {'otro': 1},
        'texto',
      ]) {
        handler = (_) => (status: 200, data: data);
        await expectLater(
          ai.chat(mensaje: 'x'),
          throwsA(isA<FormatException>().having(
              (e) => e.message, 'mensaje', 'Respuesta inválida del servidor.')),
        );
      }
    });

    test('503 con respuesta de respaldo la devuelve', () async {
      handler = (_) => (status: 503, data: {'reply': 'Respaldo'});
      expect(await ai.chat(mensaje: 'x'), 'Respaldo');
    });

    test('503 sin respaldo y 404 dicen que no está disponible', () async {
      for (final status in [503, 404]) {
        handler = (_) => (status: status, data: <String, dynamic>{});
        await expectLater(
          ai.chat(mensaje: 'x'),
          throwsA(isA<FormatException>().having((e) => e.message, 'mensaje',
              'El asistente no está disponible en este momento.')),
        );
      }
    });

    test('429 pide esperar', () async {
      handler = (_) => (status: 429, data: <String, dynamic>{});
      await expectLater(
        ai.chat(mensaje: 'x'),
        throwsA(isA<FormatException>()
            .having((e) => e.message, 'mensaje', contains('Vas muy rápido'))),
      );
    });

    test('cualquier otro fallo sugiere revisar la conexión', () async {
      handler = (_) => (status: 500, data: <String, dynamic>{});
      await expectLater(
        ai.chat(mensaje: 'x'),
        throwsA(isA<FormatException>().having(
            (e) => e.message, 'mensaje', contains('Revisa tu conexión'))),
      );
    });
  });
}
