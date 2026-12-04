// herramienta de diseño (V-0033): «Música recomendada para ti» del inicio y la pantalla Artistas (Artistas | Músicos).
// Tienda | Subastas y Músicos salen de tienda_captura.dart, subastas_captura.dart y musica_captura.dart.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:narino_cultura/core/providers/user_role_provider.dart';
import 'package:narino_cultura/features/artists/data/artist_directory_repository.dart';
import 'package:narino_cultura/features/artists/presentation/providers/artist_directory_provider.dart';
import 'package:narino_cultura/features/artists/presentation/screens/artists_screen.dart';
import 'package:narino_cultura/features/auth/data/auth_repository.dart';
import 'package:narino_cultura/features/auth/domain/auth_state.dart';
import 'package:narino_cultura/features/auth/presentation/providers/auth_provider.dart';
import 'package:narino_cultura/features/home/domain/musica_recomendada.dart';
import 'package:narino_cultura/features/home/domain/recomendaciones.dart';
import 'package:narino_cultura/features/home/presentation/screens/home_screen.dart';
import 'package:narino_cultura/features/home/presentation/screens/home_screen/recommended_music_strip.dart';
import 'package:narino_cultura/features/musicians/domain/musical_work_model.dart';
import 'package:narino_cultura/features/musicians/presentation/providers/musician_provider.dart';
import 'package:narino_cultura/features/profile/domain/profile_model.dart';

import '../support/cobd_musicos.dart';
import 'preview_support.dart';

class _ConSesion extends AuthNotifier {
  _ConSesion() : super(AuthRepository()) {
    state = const AuthState(status: AuthStatus.authenticated);
  }
}

class _Artistas extends ArtistDirectoryRepository {
  @override
  Future<OpcionesFiltroArtistas> getFilterOptions() async =>
      const OpcionesFiltroArtistas();

  @override
  Future<ArtistPage> getArtists(
          {String? search, int page = 1, Map<String, String> filtros = const {}}) async => (
        artists: [
          for (final (nombre, disciplina, ciudad) in [
            ('María Torres', 'Pintura', 'Ipiales'),
            ('Luis Zambrano', 'Artesanía', 'Sandoná'),
            ('Taller Barniz de Pasto', 'Barniz de Pasto', 'Pasto'),
          ])
            ProfileModel.fromJson({
              'slug': nombre.toLowerCase().replaceAll(' ', '-'),
              'artistic_name': nombre,
              'discipline': disciplina,
              'city': ciudad,
            }),
        ],
        total: 3,
        hasMore: false,
      );
}

MusicaRecomendada _tema(String titulo, String musico, List<String> generos, String motivo) => MusicaRecomendada(
      MusicalWorkModel.fromJson({
        'id': titulo,
        'title': titulo,
        'work_type': 'STUDIO',
        'spotify_track_url': 'https://open.spotify.com/track/demo',
        'youtube_url': 'https://youtu.be/demo',
      }),
      cobdMusico(slug: musico.toLowerCase().replaceAll(' ', '-'), name: musico, genres: generos),
      motivo,
    );

void main() {
  setUpAll(loadPreviewFonts);

  for (final dark in [false, true]) {
    testWidgets('inicio_musica', (t) async {
      await capture(t,
          name: 'app_inicio_musica',
          dark: dark,
          height: 520,
          overrides: [
            homeRecommendationsProvider.overrideWith((ref) async => Recomendaciones(musica: [
                  _tema('Cumbre del Galeras', 'Tierra de Volcanes', const ['Andina', 'Rock'], 'NEW'),
                  _tema('Marimba del Mar', 'Son del Pacífico', const ['Salsa'], 'MOST_FOLLOWED'),
                ])),
            musicianRepositoryProvider.overrideWithValue(CobdRepoMusicos(musicos: const [])),
            currentUserRoleProvider.overrideWith((ref) async => 'comprador'),
            authProvider.overrideWith((ref) => _ConSesion()),
          ],
          home: const Scaffold(body: SafeArea(child: SingleChildScrollView(child: RecommendedMusicStrip()))));
    });
    testWidgets('artistas', (t) async {
      await capture(t,
          name: 'app_artistas',
          dark: dark,
          height: 844,
          overrides: [artistDirectoryRepositoryProvider.overrideWithValue(_Artistas())],
          home: const ArtistsScreen());
    });
  }
}
