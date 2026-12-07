import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:narino_cultura/features/artworks/data/artwork_repository.dart';
import 'package:narino_cultura/features/artworks/domain/artwork_model.dart';

import '../../../support/covb_api.dart';
import '../../../support/covb_fake_adapter.dart';

void main() {
  late CovbFakeAdapter api;
  late ArtworkRepository repo;
  late CovbRespuesta Function(RequestOptions) handler;

  setUp(() {
    handler = (_) => (status: 200, data: <String, dynamic>{});
    api = covbInstalarApi((o) => handler(o));
    repo = ArtworkRepository();
  });

  ArtworkModel obra() => ArtworkModel.fromJson(
      {'id': '4', 'description': 'Vieja', 'status': 'DISPONIBLE'});

  group('mejorarConIa', () {
    test('pide la mejora y devuelve la obra con lo que guardó la IA', () async {
      handler = (_) => (
            status: 200,
            data: {
              'ai_tags': ['máscara', ''],
              'ai_description': 'Nueva',
              'model_used': 'gemini'
            }
          );

      final mejorada = await repo.mejorarConIa(obra());

      expect(api.pedidas.map((p) => '${p.method} ${p.path}'),
          ['POST /api/v1/artworks/4/ai-enhance/']);
      expect(api.pedidas.single.data, {'regenerate_description': false});
      expect(mejorada.aiDescription, 'Nueva');
      expect(mejorada.tieneSugerencia, isTrue);
      expect(mejorada.aiTags, ['máscara']);
      expect(mejorada.descripcion, 'Vieja');
      expect(mejorada.estado, 'disponible');
    });

    test('si la respuesta no trae descripción, conserva la que había',
        () async {
      handler = (_) => (
            status: 200,
            data: {
              'ai_tags': ['a']
            }
          );
      final previa = obra().copyWith(aiDescription: 'Anterior');

      final mejorada = await repo.mejorarConIa(previa);

      expect(mejorada.aiDescription, 'Anterior');
      expect(mejorada.aiTags, ['a']);
    });

    test('una respuesta que no es un objeto no cambia la obra', () async {
      handler = (_) => (status: 200, data: 'ok');
      final mejorada = await repo.mejorarConIa(obra());
      expect(mejorada.aiDescription, '');
      expect(mejorada.tieneSugerencia, isFalse);
      expect(mejorada.aiTags, isEmpty);
    });

    test('429 avisa que se usó la IA muchas veces seguidas', () async {
      handler = (_) => (status: 429, data: {'detail': 'throttled'});
      await expectLater(
        repo.mejorarConIa(obra()),
        throwsA('Usaste la IA muchas veces seguidas. Intenta en un minuto.'),
      );
    });

    test('400 (la IA falló) y 500 dicen que el servicio no está disponible',
        () async {
      for (final status in [400, 500]) {
        handler = (_) => (status: status, data: {'detail': 'fallo'});
        await expectLater(
          repo.mejorarConIa(obra()),
          throwsA('El servicio de IA no está disponible.'),
        );
      }
    });
  });

  group('decidirSugerencia (#S2)', () {
    test('usarla o descartarla devuelve la obra como quedó', () async {
      handler = (o) => (
            status: 200,
            data: {
              'id': '4',
              'description':
                  (o.data as Map)['accept'] == true ? 'Nueva' : 'Vieja',
              'ai_description': '',
              'status': 'DISPONIBLE',
            }
          );
      final previa = obra().copyWith(aiDescription: 'Nueva');

      final usada = await repo.decidirSugerencia(previa, usar: true);
      expect(api.pedidas.last.path, '/api/v1/artworks/4/ai-suggestion/');
      expect(api.pedidas.last.data, {'accept': true});
      expect((usada.descripcion, usada.tieneSugerencia), ('Nueva', false));

      final descartada = await repo.decidirSugerencia(previa, usar: false);
      expect(api.pedidas.last.data, {'accept': false});
      expect(descartada.descripcion, 'Vieja');
    });

    test('si falla lanza el mensaje del servidor', () async {
      handler = (_) => (
            status: 400,
            data: {'detail': 'Esta obra no tiene una descripción sugerida.'}
          );
      await expectLater(
        repo.decidirSugerencia(obra(), usar: true),
        throwsA('Esta obra no tiene una descripción sugerida.'),
      );
    });

    test('una respuesta que no es un objeto deja una obra vacía', () async {
      handler = (_) => (status: 200, data: 'ok');
      final obraVacia = await repo.decidirSugerencia(obra(), usar: false);
      expect(obraVacia.descripcion, '');
    });
  });
}
