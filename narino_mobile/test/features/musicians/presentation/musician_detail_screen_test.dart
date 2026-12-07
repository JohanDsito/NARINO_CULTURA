import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:narino_cultura/core/providers/user_role_provider.dart';
import 'package:narino_cultura/features/musicians/domain/musician_model.dart';
import 'package:narino_cultura/features/profile/presentation/screens/artist_public_profile_screen/artist_contacto.dart';
import 'package:narino_cultura/features/profile/presentation/screens/artist_public_profile_screen/artist_links_wrap.dart';
import 'package:narino_cultura/features/musicians/presentation/providers/musician_provider.dart';
import 'package:narino_cultura/features/musicians/presentation/screens/musician_detail_screen.dart';
import 'package:narino_cultura/features/musicians/presentation/screens/musician_detail_screen/musician_profile_header.dart';

import '../../../support/cobd_canales.dart';
import '../../../support/cobd_harness.dart';
import '../../../support/cobd_musicos.dart';
import 'package:narino_cultura/core/constants/limites.dart';
import 'package:narino_cultura/shared/widgets/design/design.dart';
import '../../../support/largo_campo.dart';
import '../../../support/test_helpers.dart';
import 'package:narino_cultura/features/artworks/domain/artwork_model.dart';
import 'package:narino_cultura/features/artworks/presentation/providers/artwork_provider.dart';

void main() {
  late CobdRepoMusicos repo;

  Future<void> abrir(WidgetTester tester,
      {String? rol = 'comprador',
      Widget? home,
      List<ArtworkModel> arte = const []}) async {
    cobdPantalla(tester, alto: 1800);
    CobdCanales(tester).instalar();
    await tester.pumpWidget(const SizedBox());
    await tester.pumpWidget(cobdApp(
      home ?? const MusicianDetailScreen(slug: 'los-andinos'),
      destinos: ['/musicians/works/publish'],
      overrides: [
        musicianRepositoryProvider.overrideWithValue(repo),
        currentUserRoleProvider.overrideWith((ref) async => rol),
        artistArtworksProvider.overrideWith(
            (ref, slug) async => slug == 'ana' ? arte : const []),
      ],
    ));
    await tester.pumpAndSettle();
  }

  setUp(() {
    repo = CobdRepoMusicos(
      detalle: cobdMusico(
        bio: '  Música andina desde Pasto.  ',
        verified: true,
        genres: ['Andina', 'Folk'],
        followers: 10,
        rating: 4.5,
        reviews: 2,
        aggregation: 'BANDA',
      ),
      obras: [
        cobdObra(
            title: 'Canción 1',
            description: 'Sobre el volcán',
            workType: 'LIVE',
            year: 2020,
            duration: 185,
            youtube: 'https://youtu.be/x',
            spotify: 'https://open.spotify.com/x',
            audioUrl: 'https://cdn.test/a.mp3',
            soundcloud: '<iframe src="https://w.soundcloud.com/x"></iframe>'),
      ],
      resenas: [
        cobdResena(id: 'r1', autor: 'Luis', rating: 5, comentario: 'Excelente'),
        cobdResena(id: 'r2', autor: 'Ana', rating: 4, comentario: null),
      ],
    );
  });

  group('pantalla', () {
    testWidgets('mientras carga muestra el indicador y luego el perfil',
        (tester) async {
      cobdPantalla(tester, alto: 1800);
      await tester.pumpWidget(cobdApp(
        const MusicianDetailScreen(slug: 'los-andinos'),
        overrides: [
          musicianRepositoryProvider.overrideWithValue(repo),
          currentUserRoleProvider.overrideWith((ref) async => null),
        ],
      ));
      expect(find.byType(CircularProgressIndicator), findsOneWidget);
      await tester.pumpAndSettle();
      expect(find.text('Los Andinos'), findsOneWidget);
    });

    testWidgets('si falla muestra el error y Reintentar vuelve a pedir',
        (tester) async {
      repo.error = 'Músico no encontrado.';
      await abrir(tester);
      expect(find.text('No pudimos abrir este perfil'), findsOneWidget);
      expect(find.textContaining('Músico no encontrado.'), findsOneWidget);

      repo.error = null;
      await tester.tap(find.text('Reintentar'));
      await tester.pumpAndSettle();
      expect(find.text('Los Andinos'), findsOneWidget);
    });
  });

  group('cabecera', () {
    testWidgets('V-0034: la foto del músico se abre en grande; sin foto no', (tester) async {
      repo.detalle = cobdMusico(photoUrl: 'https://cdn.example.com/andinos.jpg');
      await abrir(tester);
      await tester.tap(find.bySemanticsLabel('Ver foto de perfil de Los Andinos'));
      await tester.pumpAndSettle();
      expect(find.byType(NcVisorFoto), findsOneWidget);
      await tester.tap(find.byTooltip('Cerrar'));
      await tester.pumpAndSettle();
      expect(find.byType(NcVisorFoto), findsNothing);

      repo.detalle = cobdMusico();
      await abrir(tester);
      expect(find.bySemanticsLabel('Ver foto de perfil de Los Andinos'), findsNothing);
    });

    testWidgets('muestra nombre, verificado, detalle, cifras, bio y géneros',
        (tester) async {
      await abrir(tester);
      expect(find.text('Los Andinos'), findsOneWidget);
      expect(find.byIcon(Icons.verified_rounded), findsOneWidget);
      expect(find.text('Banda · Pasto'), findsOneWidget);
      expect(find.text('10'), findsOneWidget);
      expect(find.text('seguidores'), findsOneWidget);
      expect(find.text('4.5'), findsOneWidget);
      expect(find.text('reseñas'), findsOneWidget);
      expect(find.text('Música andina desde Pasto.'), findsOneWidget);
      expect(find.text('Andina'), findsOneWidget);
      expect(find.text('Folk'), findsOneWidget);
    });

    testWidgets('V-0035: muestra sus plataformas, el contacto que publicó y el teléfono, como la web',
        (tester) async {
      repo.detalle = MusicianModel.fromJson({
        'slug': 'los-andinos',
        'artistic_name': 'Los Andinos',
        'spotify_url': 'https://open.spotify.com/a',
        'contact': {'phone': '+57 312 000 0000', 'instagram_url': 'https://www.instagram.com/andinos'},
      });
      await abrir(tester);
      final pastillas = find.byType(ArtistLinksWrap);
      expect(find.descendant(of: pastillas, matching: find.text('Spotify')), findsOneWidget);
      expect(find.descendant(of: pastillas, matching: find.text('Instagram')), findsOneWidget);
      expect(find.text('+57 312 000 0000'), findsOneWidget);
    });

    testWidgets('V-0035: sin plataformas ni contacto publicado no aparece nada de eso', (tester) async {
      repo.detalle = MusicianModel.fromJson({'slug': 'los-andinos', 'artistic_name': 'Los Andinos'});
      await abrir(tester);
      expect(find.byType(ArtistLinksWrap), findsNothing);
      expect(find.byType(ArtistContacto), findsNothing);
    });

    testWidgets('sin reseñas la calificación es un guion', (tester) async {
      repo.detalle = cobdMusico(reviews: 0, rating: 0, bio: null, genres: [], city: null, aggregation: null);
      await abrir(tester);
      expect(find.text('—'), findsWidgets);
      expect(find.byIcon(Icons.verified_rounded), findsNothing);
    });

    testWidgets('un visitante logueado puede seguir; un anónimo no',
        (tester) async {
      await abrir(tester);
      expect(find.text('Seguir'), findsOneWidget);
      await tester.tap(find.text('Seguir'));
      await tester.pumpAndSettle();
      expect(find.text('Siguiendo'), findsOneWidget);
      // El contador sube con el ajuste optimista.
      expect(find.text('11'), findsOneWidget);

      await abrir(tester, rol: null);
      expect(find.text('Seguir'), findsNothing);
    });

    testWidgets('en mi propio perfil aparece "Subir obra" y no seguir',
        (tester) async {
      repo.miPerfil = cobdMusico(slug: 'los-andinos');
      await abrir(tester);
      expect(find.text('Seguir'), findsNothing);
      await tester.tap(find.text('Subir obra'));
      await tester.pumpAndSettle();
      expect(find.text('DESTINO /musicians/works/publish'), findsOneWidget);
    });

    testWidgets('el botón volver no rompe la pantalla', (tester) async {
      await abrir(tester);
      await tester.tap(find.byTooltip('Volver'));
      await tester.pumpAndSettle();
      expect(find.byType(MusicianProfileHeader), findsOneWidget);
    });
  });

  group('pestaña de obras', () {
    testWidgets('muestra la obra con tipo, año, duración, descripción y enlaces',
        (tester) async {
      await abrir(tester);
      expect(find.text('Canción 1'), findsOneWidget);
      expect(find.text('En vivo · 2020 · 3:05'), findsOneWidget);
      expect(find.text('Sobre el volcán'), findsOneWidget);
      for (final e in ['YouTube', 'Spotify', 'Audio', 'SoundCloud']) {
        expect(find.text(e), findsOneWidget, reason: e);
      }
    });

    testWidgets('tocar un enlace lo abre fuera de la app', (tester) async {
      cobdPantalla(tester, alto: 1800);
      final canales = CobdCanales(tester)..instalar();
      await tester.pumpWidget(cobdApp(
        const MusicianDetailScreen(slug: 'los-andinos'),
        overrides: [
          musicianRepositoryProvider.overrideWithValue(repo),
          currentUserRoleProvider.overrideWith((ref) async => null),
        ],
      ));
      await tester.pumpAndSettle();

      await tester.tap(find.text('YouTube'));
      await tester.tap(find.text('SoundCloud'));
      await tester.pumpAndSettle();
      expect(canales.abiertos,
          ['https://youtu.be/x', 'https://w.soundcloud.com/x']);
    });

    testWidgets('una obra mínima no muestra metadatos ni enlaces',
        (tester) async {
      repo.obras = [cobdObra(title: 'Solo título', soundcloud: '  ')];
      await abrir(tester);
      expect(find.text('Solo título'), findsOneWidget);
      expect(find.text('YouTube'), findsNothing);
      expect(find.text('SoundCloud'), findsNothing);
    });

    testWidgets('los tipos de obra se traducen', (tester) async {
      repo.obras = [
        for (final t in ['VIDEO', 'STUDIO', 'COVER', 'PODCAST', 'otro'])
          cobdObra(id: t, title: 'Obra $t', workType: t),
      ];
      await abrir(tester);
      expect(find.text('Video musical'), findsOneWidget);
      expect(find.text('Estudio'), findsOneWidget);
      expect(find.text('Cover'), findsOneWidget);
      expect(find.text('Podcast'), findsOneWidget);
      expect(find.text('otro'), findsOneWidget);
    });

    testWidgets('el embed de SoundCloud sin src se ignora y una URL directa '
        'se usa tal cual', (tester) async {
      repo.obras = [
        cobdObra(id: '1', title: 'A', soundcloud: '<iframe></iframe>'),
        cobdObra(id: '2', title: 'B', soundcloud: 'https://soundcloud.com/x'),
      ];
      await abrir(tester);
      expect(find.text('SoundCloud'), findsOneWidget);
    });

    testWidgets('si también publica arte, sus obras de arte van debajo',
        (tester) async {
      repo.detalle = MusicianModel.fromJson(
          {'slug': 'los-andinos', 'name': 'Los Andinos', 'artist_profile_slug': 'ana'});
      await abrir(tester, arte: [testArtwork(id: 'a1', titulo: 'Luna')]);

      expect(find.text('Canción 1'), findsOneWidget);
      expect(find.text('Obras de arte'), findsOneWidget);
      expect(find.text('Luna'), findsOneWidget);
    });

    testWidgets('sin obras musicales igual muestra su arte', (tester) async {
      repo
        ..obras = []
        ..detalle = MusicianModel.fromJson(
            {'slug': 'los-andinos', 'name': 'Los Andinos', 'artist_profile_slug': 'ana'});
      await abrir(tester, arte: [testArtwork(id: 'a1', titulo: 'Luna')]);

      expect(find.text('Aún no hay obras'), findsOneWidget);
      expect(find.text('Luna'), findsOneWidget);
    });

    testWidgets('con perfil de artista sin obras no aparece la sección de arte',
        (tester) async {
      repo.detalle = MusicianModel.fromJson(
          {'slug': 'los-andinos', 'name': 'Los Andinos', 'artist_profile_slug': 'ana'});
      await abrir(tester);

      expect(find.text('Obras de arte'), findsNothing);
    });

    testWidgets('sin obras lo explica', (tester) async {
      repo.obras = [];
      await abrir(tester);
      expect(find.text('Aún no hay obras'), findsOneWidget);
    });

    testWidgets('si las obras fallan, Reintentar las vuelve a pedir',
        (tester) async {
      await abrir(tester);
      // Detalle OK pero las obras fallan: se simula cambiando el repo después.
      repo.error = 'sin red';
      final c = ProviderScope.containerOf(
          tester.element(find.byType(MusicianProfileHeader)));
      c.invalidate(musicianWorksProvider('los-andinos'));
      await tester.pumpAndSettle();
      expect(find.text('No pudimos cargar las obras'), findsOneWidget);

      repo.error = null;
      await tester.tap(find.text('Reintentar'));
      await tester.pumpAndSettle();
      expect(find.text('Canción 1'), findsOneWidget);
    });
  });

  group('pestaña de reseñas', () {
    Future<void> irAResenas(WidgetTester tester) async {
      await tester.tap(find.text('Reseñas'));
      await tester.pumpAndSettle();
    }

    testWidgets('muestra promedio, cantidad y cada reseña', (tester) async {
      await abrir(tester);
      await irAResenas(tester);
      expect(find.text('4.5'), findsWidgets);
      expect(find.text('2 reseñas'), findsOneWidget);
      expect(find.text('Luis'), findsOneWidget);
      expect(find.text('Excelente'), findsOneWidget);
      expect(find.text('Ana'), findsOneWidget);
    });

    testWidgets('con una reseña dice "1 reseña"; sin reseñas lo dice',
        (tester) async {
      repo.resenas = [cobdResena()];
      await abrir(tester);
      await irAResenas(tester);
      expect(find.text('1 reseña'), findsOneWidget);

      repo.resenas = [];
      await abrir(tester);
      await irAResenas(tester);
      expect(find.text('Sin reseñas todavía'), findsOneWidget);
    });

    testWidgets('si fallan las reseñas lo explica', (tester) async {
      await abrir(tester);
      repo.error = 'sin red';
      ProviderScope.containerOf(
              tester.element(find.byType(MusicianProfileHeader)))
          .invalidate(musicianReviewsProvider('los-andinos'));
      await irAResenas(tester);
      expect(find.text('No pudimos cargar las reseñas'), findsOneWidget);
    });

    testWidgets('el dueño del perfil y los anónimos no pueden reseñar',
        (tester) async {
      repo.miPerfil = cobdMusico(slug: 'los-andinos');
      await abrir(tester);
      await irAResenas(tester);
      expect(find.text('Escribir una reseña'), findsNothing);

      repo.miPerfil = null;
      await abrir(tester, rol: null);
      await irAResenas(tester);
      expect(find.text('Escribir una reseña'), findsNothing);
    });

    testWidgets('MO-EXP-02: la reseña corta en los mismos límites que la web', (tester) async {
      await abrir(tester);
      await irAResenas(tester);
      await tester.tap(find.text('Escribir una reseña'));
      await tester.pumpAndSettle();
      expect(largoDelCampo(tester, 'Cuéntanos tu experiencia (opcional)'), Limites.resena);
    });

    testWidgets('escribir una reseña pide estrellas y la publica',
        (tester) async {
      await abrir(tester);
      await irAResenas(tester);
      await tester.tap(find.text('Escribir una reseña'));
      await tester.pumpAndSettle();
      expect(find.text('Reseña para Los Andinos'), findsOneWidget);

      // Sin estrellas no se envía.
      await tester.tap(find.text('Publicar reseña'));
      await tester.pumpAndSettle();
      expect(find.text('Elige de 1 a 5 estrellas.'), findsOneWidget);
      expect(repo.resenasEnviadas, isEmpty);

      await tester.tap(find.byTooltip('4 estrellas'));
      await tester.pump();
      await tester.enterText(find.byType(TextField).last, 'Gran concierto');
      await tester.tap(find.text('Publicar reseña'));
      await tester.pumpAndSettle();

      expect(repo.resenasEnviadas.single,
          (slug: 'los-andinos', rating: 4, comment: 'Gran concierto'));
      expect(find.text('¡Gracias por tu reseña!'), findsOneWidget);
      expect(find.text('Reseña para Los Andinos'), findsNothing);
    });

    testWidgets('si se cierra la hoja mientras se publica, no pasa nada',
        (tester) async {
      final puerta = Completer<void>();
      repo.puertaResena = puerta.future;
      await abrir(tester);
      await irAResenas(tester);
      await tester.tap(find.text('Escribir una reseña'));
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('4 estrellas'));
      await tester.pump();
      await tester.tap(find.text('Publicar reseña'));
      await tester.pump();

      Navigator.of(tester.element(find.text('Reseña para Los Andinos'))).pop();
      await tester.pumpAndSettle();
      puerta.complete();
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
      expect(find.text('¡Gracias por tu reseña!'), findsNothing);
    });

    testWidgets('si publicar falla, muestra el error y deja la hoja abierta',
        (tester) async {
      repo.errorResena = 'Ya reseñaste a este músico.';
      await abrir(tester);
      await irAResenas(tester);
      await tester.tap(find.text('Escribir una reseña'));
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('1 estrella'));
      await tester.pump();
      await tester.tap(find.text('Publicar reseña'));
      await tester.pumpAndSettle();

      expect(find.text('Ya reseñaste a este músico.'), findsOneWidget);
      expect(find.text('Reseña para Los Andinos'), findsOneWidget);
    });
  });
}
