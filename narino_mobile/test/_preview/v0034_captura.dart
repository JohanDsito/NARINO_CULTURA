// herramienta de diseño (V-0034): los filtros de Artistas y Músicos (la barra y el panel) y el visor de la foto.
// Además de OUT, FONTS e ICONS, pide --dart-define=FOTO=<png> para la foto del visor.
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:narino_cultura/core/providers/user_role_provider.dart';
import 'package:narino_cultura/features/artists/data/artist_directory_repository.dart';
import 'package:narino_cultura/features/artists/presentation/providers/artist_directory_provider.dart';
import 'package:narino_cultura/features/artists/presentation/screens/artists_screen.dart';
import 'package:narino_cultura/features/musicians/domain/musician_model.dart';
import 'package:narino_cultura/features/musicians/presentation/providers/musician_provider.dart';
import 'package:narino_cultura/features/musicians/presentation/screens/musicians_screen.dart';
import 'package:narino_cultura/features/profile/domain/profile_model.dart';
import 'package:narino_cultura/shared/directorio/filtros_directorio.dart';
import 'package:narino_cultura/shared/widgets/design/design.dart';

import '../support/cobd_musicos.dart';
import 'preview_support.dart';

const _foto = String.fromEnvironment('FOTO');

class _Artistas extends ArtistDirectoryRepository {
  @override
  Future<OpcionesFiltroArtistas> getFilterOptions() async => const OpcionesFiltroArtistas(
        disciplinas: ['Artesanía', 'Barniz de Pasto', 'Escultura', 'Fotografía', 'Pintura'],
        ciudades: ['Ipiales', 'Pasto', 'Sandoná', 'Túquerres'],
        oficios: ['Barniz de Pasto', 'Murales', 'Talla en madera', 'Talla en piedra'],
      );

  @override
  Future<ArtistPage> getArtists(
          {String? search, int page = 1, Map<String, String> filtros = const {}}) async =>
      (
        artists: [
          for (final (nombre, disciplina) in [
            ('Barniz del Sur', 'Barniz de Pasto'),
            ('Taller del Volcán', 'Escultura'),
          ])
            ProfileModel.fromJson({
              'slug': nombre.toLowerCase().replaceAll(' ', '-'),
              'artistic_name': nombre,
              'discipline': disciplina,
              'city': 'Pasto',
              'is_endorsed': true,
            }),
        ],
        total: 2,
        hasMore: false,
      );
}

CobdRepoMusicos _musicos() => CobdRepoMusicos(
      musicos: [
        cobdMusico(slug: 'tierra-volcanes', name: 'Tierra de Volcanes', genres: const ['Andina', 'Rock'], verified: true),
        cobdMusico(slug: 'duo-galeras', name: 'Dúo Galeras', aggregation: 'DUO', followers: 4),
      ],
      generos: const [
        MusicGenreModel(id: 1, name: 'Andina', slug: 'andina'),
        MusicGenreModel(id: 2, name: 'Rock', slug: 'rock'),
        MusicGenreModel(id: 3, name: 'Salsa', slug: 'salsa'),
      ],
    )..ciudades = ['Ipiales', 'Pasto', 'Tumaco'];

Future<void> Function(WidgetTester) _filtrar<T extends Widget>(
        void Function(ProviderContainer, FiltrosDirectorio) poner, FiltrosDirectorio filtros,
        {bool panel = false}) =>
    (t) async {
      poner(ProviderScope.containerOf(t.element(find.byType(T))), filtros);
      for (var i = 0; i < 4; i++) {
        await t.pump(const Duration(milliseconds: 200));
      }
      if (panel) await t.tap(find.byType(ActionChip));
    };

void main() {
  setUpAll(loadPreviewFonts);
  const artistas = FiltrosDirectorio({'city': 'Pasto', 'endorsed': 'true'});
  const musicos = FiltrosDirectorio({'genre': 'andina', 'city': 'Pasto', 'ordering': '-followers_count'});
  void ponerArtistas(ProviderContainer c, FiltrosDirectorio f) => c.read(artistDirectoryProvider.notifier).setFiltros(f);
  void ponerMusicos(ProviderContainer c, FiltrosDirectorio f) => c.read(musicianListProvider.notifier).setFiltros(f);

  for (final dark in [false, true]) {
    for (final panel in [false, true]) {
      testWidgets('artistas ${panel ? 'panel' : 'filtros'}', (t) async {
        await capture(t,
            name: panel ? 'app_artistas_panel' : 'app_artistas_filtros',
            dark: dark,
            overrides: [artistDirectoryRepositoryProvider.overrideWithValue(_Artistas())],
            home: const ArtistsScreen(),
            interact: _filtrar<ArtistsScreen>(ponerArtistas, artistas, panel: panel));
      });
      testWidgets('musicos ${panel ? 'panel' : 'filtros'}', (t) async {
        await capture(t,
            name: panel ? 'app_musicos_panel' : 'app_musicos_filtros',
            dark: dark,
            overrides: [
              musicianRepositoryProvider.overrideWithValue(_musicos()),
              currentUserRoleProvider.overrideWith((ref) async => 'comprador'),
            ],
            home: const MusiciansScreen(),
            interact: _filtrar<MusiciansScreen>(ponerMusicos, musicos, panel: panel));
      });
    }
    testWidgets('visor', (t) async {
      final imagen = MemoryImage(File(_foto).readAsBytesSync());
      await capture(t,
          name: 'app_visor_foto',
          dark: dark,
          home: Builder(
            builder: (context) => Scaffold(
              body: Center(
                child: TextButton(
                  onPressed: () => NcVisorFoto.abrir(context, imagen: imagen, nombre: 'Taller del Volcán'),
                  child: const Text('abrir'),
                ),
              ),
            ),
          ),
          interact: (t) async {
            await t.runAsync(() => precacheImage(imagen, t.element(find.text('abrir'))));
            await t.tap(find.text('abrir'));
          });
    });
  }
}
