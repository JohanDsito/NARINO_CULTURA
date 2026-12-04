import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:narino_cultura/core/utils/categorias_recientes.dart';
import 'package:narino_cultura/features/artworks/data/artwork_repository.dart';
import 'package:narino_cultura/features/artworks/domain/artwork_model.dart';
import 'package:narino_cultura/features/artworks/presentation/providers/artwork_provider.dart';
import 'package:narino_cultura/features/auth/data/auth_repository.dart';
import 'package:narino_cultura/features/auth/domain/auth_state.dart';
import 'package:narino_cultura/features/auth/presentation/providers/auth_provider.dart';
import 'package:narino_cultura/features/events/domain/event_model.dart';
import 'package:narino_cultura/features/home/data/recomendaciones_service.dart';
import 'package:narino_cultura/features/home/domain/evento_recomendado.dart';
import 'package:narino_cultura/features/home/domain/obra_recomendada.dart';
import 'package:narino_cultura/features/home/domain/recomendaciones.dart';
import 'package:narino_cultura/features/home/presentation/screens/home_screen.dart';
import 'package:narino_cultura/features/home/presentation/screens/home_screen/recommended_strip.dart';

import '../../support/covb_api.dart';
import '../../support/covb_app.dart';
import '../../support/test_helpers.dart';

/// Sesión iniciada sin tocar la red.
class _ConSesion extends AuthNotifier {
  _ConSesion() : super(AuthRepository()) {
    state = const AuthState(status: AuthStatus.authenticated);
  }
}

/// Repositorio de obras que devuelve una obra con categoría.
class _RepoConCategoria extends ArtworkRepository {
  @override
  Future<ArtworkModel> getDetail(String id) async => ArtworkModel(
        id: id,
        titulo: 'Grabado',
        descripcion: '',
        categoria: 'Grabado',
        categoriaId: 7,
        estado: 'disponible',
        imagenes: const [],
        artistaId: 'a1',
        artistaNombre: 'Ana',
        viewsCount: 0,
        esFavorito: false,
        creadoEn: DateTime(2026, 1, 1),
      );

  @override
  Future<({List<ArtworkModel> artworks, int total})> getCatalog({
    String? search,
    String? categoria,
    String? tecnica,
    String? ordenarPor,
    double? precioMin,
    double? precioMax,
    int page = 1,
  }) async =>
      (artworks: const <ArtworkModel>[], total: 0);
}

Map<String, dynamic> _obraJson(String id, String motivo) => {
      'id': id,
      'title': 'Obra $id',
      'status': 'DISPONIBLE',
      'images': const [],
      'price': '150000.00',
      'recommendation_reason': motivo,
    };

Map<String, dynamic> _eventoJson(String id, String motivo) => {
      'id': id,
      'title': 'Evento $id',
      'event_type': 'CONCIERTO',
      'start_date': '2026-12-05T19:00:00Z',
      'location': 'Pasto',
      'recommendation_reason': motivo,
    };

EventModel _evento(String id) => EventModel(
      id: id,
      nombre: 'Concierto $id',
      tipo: 'concierto',
      fecha: DateTime(2026, 12, 5, 19),
      lugar: 'Pasto',
      artistasRelacionados: const [],
      esDestacado: false,
      esPasado: false,
      estaSuscrito: false,
    );

void main() {
  setUp(() => FlutterSecureStorage.setMockInitialValues({}));

  group('Recomendaciones.fromJson', () {
    test('lee obras y eventos con su motivo', () {
      final r = Recomendaciones.fromJson({
        'artworks': [_obraJson('a1', 'FOLLOWED_ARTIST'), 'basura'],
        'events': [_eventoJson('e1', 'UPCOMING')],
      });
      expect(r.obras.single.obra.id, 'a1');
      expect(r.obras.single.motivo, 'FOLLOWED_ARTIST');
      expect(r.eventos.single.evento.id, 'e1');
      expect(r.eventos.single.motivo, 'UPCOMING');
      expect(r.vacio, isFalse);
    });

    test('listas ausentes o que no son listas dan vacío; sin motivo, texto vacío',
        () {
      final r = Recomendaciones.fromJson({'artworks': 'x'});
      expect(r.vacio, isTrue);
      final sinMotivo = Recomendaciones.fromJson({
        'artworks': [
          {..._obraJson('a2', ''), 'recommendation_reason': null}
        ],
      });
      expect(sinMotivo.obras.single.motivo, '');
      expect(const Recomendaciones(eventos: []).vacio, isTrue);
    });
  });

  group('RecomendacionesService', () {
    test('manda las categorías recientes y lee la respuesta', () async {
      final api = covbInstalarApi((_) => (
            status: 200,
            data: {
              'artworks': [_obraJson('a1', 'CATEGORY')],
              'events': <Object>[],
            }
          ));
      final r = await RecomendacionesService().obtener([3, 1]);
      expect(api.pedidas.single.path, '/api/v1/artworks/recommendations/');
      expect(api.pedidas.single.queryParameters, {'categories': '3,1'});
      expect(r.obras.single.motivo, 'CATEGORY');
    });

    test('sin categorías no manda el parámetro; una respuesta rara da vacío',
        () async {
      final api = covbInstalarApi((_) => (status: 200, data: 'nada'));
      final r = await RecomendacionesService().obtener(const []);
      expect(api.pedidas.single.queryParameters, isEmpty);
      expect(r.vacio, isTrue);
    });
  });

  test('homeRecommendationsProvider usa las categorías del teléfono', () async {
    FlutterSecureStorage.setMockInitialValues(
        {CategoriasRecientes.clave: '[4]'});
    final api = covbInstalarApi((_) => (
          status: 200,
          data: {
            'artworks': <Object>[],
            'events': [_eventoJson('e1', 'EVENT_TYPE')],
          }
        ));
    final c = ProviderContainer();
    addTearDown(c.dispose);
    final r = await c.read(homeRecommendationsProvider.future);
    expect(api.pedidas.single.queryParameters, {'categories': '4'});
    expect(r.eventos.single.motivo, 'EVENT_TYPE');
  });

  group('la app recuerda las categorías que se consultan', () {
    test('al abrir el detalle de una obra', () async {
      final c = ProviderContainer(overrides: [
        artworkRepositoryProvider.overrideWithValue(_RepoConCategoria()),
      ]);
      addTearDown(c.dispose);
      await c.read(artworkDetailProvider('9').future);
      await Future<void>.delayed(Duration.zero);
      expect(await const CategoriasRecientes().leer(), [7]);
    });

    test('al filtrar el catálogo por categoría', () async {
      final n = ArtworkNotifier(_RepoConCategoria());
      addTearDown(n.dispose);
      n.setCategoria('5');
      await Future<void>.delayed(Duration.zero);
      expect(await const CategoriasRecientes().leer(), [5]);
    });
  });

  group('RecommendedStrip', () {
    Future<void> pintar(WidgetTester t, Recomendaciones? r,
        {bool sesion = false, bool error = false}) async {
      await t.pumpWidget(covbApp(
        const SingleChildScrollView(child: RecommendedStrip()),
        overrides: [
          homeRecommendationsProvider.overrideWith((ref) async {
            if (error) throw Exception('sin red');
            return r!;
          }),
          if (sesion) authProvider.overrideWith((ref) => _ConSesion()),
        ],
      ));
      await t.pumpAndSettle();
    }

    final datos = Recomendaciones(
      obras: [
        ObraRecomendada(testArtwork(id: 'a1', titulo: 'Del seguido'),
            'FOLLOWED_ARTIST'),
        ObraRecomendada(testArtwork(id: 'a2', titulo: 'Rara'), 'DESCONOCIDO'),
      ],
      eventos: [EventoRecomendado(_evento('ev1'), 'EVENT_TYPE')],
    );

    testWidgets('con sesión: título, obras y eventos con su motivo',
        (t) async {
      await pintar(t, datos, sesion: true);
      expect(find.text('Recomendado para ti'), findsOneWidget);
      expect(find.text('Del seguido'), findsOneWidget);
      expect(find.text('Artista que sigues'), findsOneWidget);
      expect(find.text('Recomendado'), findsOneWidget);
      expect(find.text('Concierto ev1'), findsOneWidget);
      expect(find.text('Por tus eventos'), findsOneWidget);
      await t.tap(find.text('Concierto ev1'));
      await t.pumpAndSettle();
      expect(find.text('ruta: /events/ev1'), findsOneWidget);
    });

    testWidgets('sin sesión: «Populares esta semana»; solo eventos, sin franja',
        (t) async {
      await pintar(t,
          Recomendaciones(eventos: [EventoRecomendado(_evento('e2'), 'UPCOMING')]));
      expect(find.text('Populares esta semana'), findsOneWidget);
      expect(find.text('Próximamente'), findsOneWidget);
      expect(find.byType(ListView), findsNothing);
    });

    testWidgets('sin recomendaciones o con error, no se muestra', (t) async {
      await pintar(t, const Recomendaciones());
      expect(find.text('Populares esta semana'), findsNothing);
      await pintar(t, null, error: true);
      expect(find.text('Populares esta semana'), findsNothing);
    });
  });
}
