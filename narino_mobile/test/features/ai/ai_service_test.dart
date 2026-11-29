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

  group('getArtworkRecommendations', () {
    Map<String, dynamic> obra(int i) =>
        {'id': '$i', 'title': 'Obra $i', 'created_at': '2025-01-01T00:00:00Z'};

    test('lee una lista directa', () async {
      handler = (_) => (status: 200, data: [obra(1), 'x', obra(2)]);
      final r = await ai.getArtworkRecommendations();
      expect(r.map((o) => o.id), ['1', '2']);
      expect(api.pedidas.single.queryParameters,
          {'page_size': 10, 'ordering': '-views_count'});
    });

    test('lee la lista dentro de results', () async {
      handler = (_) => (
            status: 200,
            data: {
              'results': [obra(3)]
            }
          );
      expect((await ai.getArtworkRecommendations()).single.id, '3');
    });

    test('un formato desconocido o un fallo dan lista vacía', () async {
      handler = (_) => (status: 200, data: {'results': 'x'});
      expect(await ai.getArtworkRecommendations(), isEmpty);
      handler = (_) => (status: 500, data: null);
      expect(await ai.getArtworkRecommendations(), isEmpty);
    });
  });

  group('getEventRecommendations', () {
    Map<String, dynamic> evento(int i) => {
          'id': '$i',
          'title': 'Evento $i',
          'start_date': '2030-01-01T10:00:00Z',
        };

    test('lee una lista directa', () async {
      handler = (_) => (status: 200, data: [evento(1), 5]);
      final r = await ai.getEventRecommendations();
      expect(r.map((e) => e.id), ['1']);
      expect(api.pedidas.single.path, '/api/v1/events/');
    });

    test('lee la lista dentro de results', () async {
      handler = (_) => (
            status: 200,
            data: {
              'results': [evento(2)]
            }
          );
      expect((await ai.getEventRecommendations()).single.id, '2');
    });

    test('un formato desconocido o un fallo dan lista vacía', () async {
      handler = (_) => (status: 200, data: 'x');
      expect(await ai.getEventRecommendations(), isEmpty);
      handler = (_) => (status: 500, data: null);
      expect(await ai.getEventRecommendations(), isEmpty);
    });
  });
}
