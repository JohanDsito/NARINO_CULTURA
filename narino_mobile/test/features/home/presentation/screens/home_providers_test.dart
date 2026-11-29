import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:narino_cultura/features/home/presentation/screens/home_screen.dart';

import '../../../../support/covb_api.dart';
import '../../../../support/covb_fake_adapter.dart';

Map<String, dynamic> _obra(int i, {int vistas = 0}) => {
      'id': '$i',
      'title': 'Obra $i',
      'price': '1000',
      'views_count': vistas,
      'created_at': '2025-01-01T00:00:00Z',
    };

Map<String, dynamic> _evento(String id, DateTime inicio, {DateTime? fin}) => {
      'id': id,
      'title': 'Evento $id',
      'start_date': inicio.toUtc().toIso8601String(),
      if (fin != null) 'end_date': fin.toUtc().toIso8601String(),
    };

void main() {
  late CovbFakeAdapter api;
  CovbRespuesta Function(RequestOptions) handler =
      (_) => (status: 200, data: <String, dynamic>{});

  setUp(() {
    handler = (_) => (status: 200, data: <String, dynamic>{});
    api = covbInstalarApi((o) => handler(o));
  });

  ProviderContainer contenedor() {
    final c = ProviderContainer();
    addTearDown(c.dispose);
    return c;
  }

  test('formatCOP separa los miles con punto', () {
    expect(formatCOP(0), r'$0');
    expect(formatCOP(999), r'$999');
    expect(formatCOP(1000), r'$1.000');
    expect(formatCOP(2500000), r'$2.500.000');
  });

  group('homeFeaturedArtworksProvider', () {
    test('pide el catálogo por relevancia y recorta al límite', () async {
      handler = (_) => (
            status: 200,
            data: {
              'results': [for (var i = 0; i < 12; i++) _obra(i)],
              'count': 12,
            }
          );
      final c = contenedor();
      final obras = await c.read(homeFeaturedArtworksProvider(3).future);
      expect(obras.map((o) => o.id), ['0', '1', '2']);
      expect(api.pedidas.single.queryParameters['ordering'], '-views_count');
    });

    test('un error del servidor se propaga como mensaje', () async {
      handler = (_) => (status: 500, data: {'detail': 'x'});
      final c = contenedor();
      await expectLater(
        c.read(homeFeaturedArtworksProvider(3).future),
        throwsA(isA<String>()),
      );
    });
  });

  group('homeUpcomingEventsProvider', () {
    test('descarta los pasados, ordena por fecha y recorta', () async {
      final ahora = DateTime.now();
      handler = (_) => (
            status: 200,
            data: {
              'results': [
                _evento('tarde', ahora.add(const Duration(days: 10)),
                    fin: ahora.add(const Duration(days: 10, hours: 3))),
                _evento('pasado', ahora.subtract(const Duration(days: 5)),
                    fin: ahora.subtract(const Duration(days: 5, hours: -2))),
                _evento('pronto', ahora.add(const Duration(days: 1)),
                    fin: ahora.add(const Duration(days: 1, hours: 3))),
                _evento('medio', ahora.add(const Duration(days: 4)),
                    fin: ahora.add(const Duration(days: 4, hours: 3))),
              ],
            }
          );
      final c = contenedor();
      final eventos = await c.read(homeUpcomingEventsProvider(2).future);
      expect(eventos.map((e) => e.id), ['pronto', 'medio']);
    });
  });

  group('homeAiArtworkRecommendationsProvider', () {
    test('usa las obras más vistas y recorta al límite', () async {
      handler = (_) => (
            status: 200,
            data: {
              'results': [for (var i = 0; i < 5; i++) _obra(i, vistas: 10 - i)],
            }
          );
      final c = contenedor();
      final obras = await c.read(homeAiArtworkRecommendationsProvider(2).future);
      expect(obras, hasLength(2));
      expect(api.pedidas.single.queryParameters,
          {'page_size': 10, 'ordering': '-views_count'});
    });

    test('si el servidor falla devuelve una lista vacía', () async {
      handler = (_) => (status: 500, data: null);
      final c = contenedor();
      expect(await c.read(homeAiArtworkRecommendationsProvider(2).future),
          isEmpty);
    });
  });
}
