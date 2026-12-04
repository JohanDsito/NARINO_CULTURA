import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:narino_cultura/core/providers/user_role_provider.dart';
import 'package:narino_cultura/features/auth/data/auth_repository.dart';
import 'package:narino_cultura/features/auth/domain/auth_state.dart';
import 'package:narino_cultura/features/auth/presentation/providers/auth_provider.dart';
import 'package:narino_cultura/features/home/domain/musica_recomendada.dart';
import 'package:narino_cultura/features/home/domain/recomendaciones.dart';
import 'package:narino_cultura/features/home/presentation/screens/home_screen.dart';
import 'package:narino_cultura/features/home/presentation/screens/home_screen/recommended_music_strip.dart';
import 'package:narino_cultura/features/musicians/domain/musician_model.dart';
import 'package:narino_cultura/features/musicians/presentation/providers/musician_provider.dart';

import '../../support/cobd_musicos.dart';
import '../../support/covb_app.dart';
import '../../support/test_helpers.dart';

/// Sesión iniciada sin tocar la red.
class _ConSesion extends AuthNotifier {
  _ConSesion() : super(AuthRepository()) {
    state = const AuthState(status: AuthStatus.authenticated);
  }
}

Map<String, dynamic> _temaJson(String id, {Map<String, dynamic>? musico, String motivo = 'NEW'}) => {
      'id': id,
      'title': 'Tema $id',
      'work_type': 'STUDIO',
      'youtube_url': 'https://youtu.be/abc',
      'recommendation_reason': motivo,
      if (musico != null) 'musician': musico,
    };

void main() {
  setUpAll(ensureApiClientInitialized);
  setUp(() => FlutterSecureStorage.setMockInitialValues({}));

  group('Recomendaciones.fromJson con música (V-0033)', () {
    test('lee cada tema con su músico y su motivo; uno sin músico no entra', () {
      final r = Recomendaciones.fromJson({
        'music': [
          _temaJson('t1', motivo: 'FOLLOWED_MUSICIAN', musico: {
            'slug': 'los-andinos',
            'artistic_name': 'Los Andinos',
            'avatar_url': 'https://cdn.example.com/m.jpg',
            'genres': ['Andina'],
            'followers_count': 4,
            'is_following': true,
          }),
          _temaJson('t2'),
        ],
      });
      expect(r.musica, hasLength(1));
      final m = r.musica.single;
      expect((m.tema.title, m.tema.youtubeUrl, m.motivo), ('Tema t1', 'https://youtu.be/abc', 'FOLLOWED_MUSICIAN'));
      expect((m.musico.slug, m.musico.name, m.musico.photoUrl), ('los-andinos', 'Los Andinos', 'https://cdn.example.com/m.jpg'));
      expect(m.musico.genres, ['Andina']);
      expect((m.musico.isFollowing, m.musico.followersCount), (true, 4));
    });

    test('una versión anterior del backend no manda música: queda vacía', () {
      expect(Recomendaciones.fromJson(const {}).musica, isEmpty);
      // Sin foto, ni completa ni compacta
      expect(MusicianModel.fromJson(const {'slug': 'x', 'avatar_url': ''}).photoUrl, isNull);
    });
  });

  group('RecommendedMusicStrip', () {
    late CobdRepoMusicos repo;

    MusicaRecomendada recomendada(String id, {String motivo = 'NEW', List<String> generos = const ['Andina', 'Rock']}) =>
        MusicaRecomendada(
          MusicalWorkModel.fromJson(_temaJson(id)),
          cobdMusico(slug: 'los-andinos', name: 'Los Andinos', genres: generos),
          motivo,
        );

    Future<void> pintar(WidgetTester t, Recomendaciones r, {bool sesion = false}) async {
      repo = CobdRepoMusicos(musicos: [cobdMusico(slug: 'los-andinos', name: 'Los Andinos')]);
      await t.pumpWidget(covbApp(
        const SingleChildScrollView(child: RecommendedMusicStrip()),
        overrides: [
          homeRecommendationsProvider.overrideWith((ref) async => r),
          musicianRepositoryProvider.overrideWithValue(repo),
          currentUserRoleProvider.overrideWith((ref) async => sesion ? 'comprador' : null),
          if (sesion) authProvider.overrideWith((ref) => _ConSesion()),
        ],
      ));
      await t.pumpAndSettle();
    }

    testWidgets('con sesión: el título, la tarjeta del tema, el músico, sus géneros, el motivo y «Seguir»', (t) async {
      await pintar(t, Recomendaciones(musica: [recomendada('t1', motivo: 'GENRE'), recomendada('t2', generos: const [])]),
          sesion: true);
      expect(find.text('Música recomendada para ti'), findsOneWidget);
      expect(find.text('Tema t1'), findsOneWidget);
      expect(find.text('Andina · Rock'), findsOneWidget);
      expect(find.text('Por tus géneros'), findsOneWidget);
      expect(find.text('Nuevo'), findsOneWidget);
      // El mismo enlace para ver el video que en el detalle del músico
      expect(find.text('YouTube'), findsNWidgets(2));
      expect(find.text('Seguir'), findsNWidgets(2));

      // «Seguir» usa el estado de toda la app (V-0032): las dos tarjetas del mismo músico cambian
      await t.tap(find.text('Seguir').first);
      await t.pumpAndSettle();
      expect(find.text('Siguiendo'), findsNWidgets(2));
      expect(repo.seguidos, ['los-andinos']);

      await t.tap(find.text('Los Andinos').first);
      await t.pumpAndSettle();
      expect(find.text('ruta: /musicians/los-andinos'), findsOneWidget);
    });

    testWidgets('sin sesión: «Música nueva y lo más seguido» y sin «Seguir»', (t) async {
      await pintar(t, Recomendaciones(musica: [recomendada('t1', motivo: 'MOST_FOLLOWED')]));
      expect(find.text('Música nueva y lo más seguido'), findsOneWidget);
      expect(find.text('Lo más seguido'), findsOneWidget);
      expect(find.text('Seguir'), findsNothing);
    });

    testWidgets('sin música no se muestra', (t) async {
      await pintar(t, const Recomendaciones());
      expect(find.text('Música nueva y lo más seguido'), findsNothing);
      expect(find.byType(RecommendedMusicStrip), findsOneWidget);
    });
  });
}
