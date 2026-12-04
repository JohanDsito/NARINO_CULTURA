import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:narino_cultura/features/profile/presentation/screens/artist_public_profile_screen/artist_avatar.dart';
import 'package:narino_cultura/features/profile/presentation/screens/artist_public_profile_screen/artist_links_wrap.dart';
import 'package:narino_cultura/features/profile/presentation/screens/artist_public_profile_screen/artist_stat.dart';
import 'package:narino_cultura/features/profile/presentation/screens/artist_public_profile_screen/follow_artist_button.dart';

import '../../../../support/test_helpers.dart';

void main() {
  group('ArtistAvatar', () {
    testWidgets('sin foto muestra la inicial en mayúscula', (tester) async {
      await tester.pumpWidget(wrap(const Scaffold(
          body: ArtistAvatar(nombre: 'ana díaz', fotoUrl: null))));

      expect(find.text('A'), findsOneWidget);
    });

    testWidgets('con foto vacía también usa la inicial', (tester) async {
      await tester.pumpWidget(wrap(
          const Scaffold(body: ArtistAvatar(nombre: 'Luis', fotoUrl: ''))));

      expect(find.text('L'), findsOneWidget);
    });

    testWidgets('sin nombre muestra un signo de interrogación', (tester) async {
      await tester
          .pumpWidget(wrap(const Scaffold(body: ArtistAvatar(nombre: ''))));

      expect(find.text('?'), findsOneWidget);
    });

    testWidgets('con foto usa la imagen de red y no la inicial',
        (tester) async {
      await tester.pumpWidget(wrap(const Scaffold(
          body: ArtistAvatar(nombre: 'Ana', fotoUrl: 'http://x/foto.png'))));

      final avatar = tester.widget<CircleAvatar>(find.byType(CircleAvatar));
      expect(avatar.backgroundImage, isA<CachedNetworkImageProvider>());
      expect(find.text('A'), findsNothing);
      // La descarga real falla sin red ni plugins: no es parte de la prueba.
      expect(tester.takeException(), isNull);
    });
  });

  group('ArtistLinksWrap', () {
    testWidgets('muestra el nombre y el ícono de cada red', (tester) async {
      await tester.pumpWidget(wrap(const Scaffold(
        body: ArtistLinksWrap(links: [
          MapEntry('instagram', 'https://i'),
          MapEntry('facebook', 'https://f'),
          MapEntry('tiktok', 'https://t'),
          MapEntry('website', 'https://w'),
          MapEntry('youtube', 'https://y'),
          MapEntry('spotify', 'https://s'),
          MapEntry('soundcloud', 'https://sc'),
          MapEntry('apple_music', 'https://a'),
          MapEntry('otra', 'https://o'),
        ]),
      )));

      expect(find.text('YouTube'), findsOneWidget);
      expect(find.byIcon(Icons.smart_display_outlined), findsOneWidget);
      // V-0035: las plataformas de música del perfil de músico
      expect(find.text('Spotify'), findsOneWidget);
      expect(find.byIcon(Icons.graphic_eq_rounded), findsOneWidget);
      expect(find.text('SoundCloud'), findsOneWidget);
      expect(find.byIcon(Icons.cloud_outlined), findsOneWidget);
      expect(find.text('Apple Music'), findsOneWidget);
      expect(find.byIcon(Icons.music_note_rounded), findsOneWidget);

      expect(find.text('Instagram'), findsOneWidget);
      expect(find.text('Facebook'), findsOneWidget);
      expect(find.text('TikTok'), findsOneWidget);
      expect(find.text('Sitio web'), findsOneWidget);
      expect(find.text('otra'), findsOneWidget);
      expect(find.byIcon(Icons.camera_alt_outlined), findsOneWidget);
      expect(find.byIcon(Icons.facebook_rounded), findsOneWidget);
      expect(find.byIcon(Icons.music_video_outlined), findsOneWidget);
      // Sitio web y red desconocida comparten el ícono genérico.
      expect(find.byIcon(Icons.language_rounded), findsNWidgets(2));
    });

    testWidgets('sin enlaces no dibuja nada', (tester) async {
      await tester
          .pumpWidget(wrap(const Scaffold(body: ArtistLinksWrap(links: []))));

      expect(find.byType(Icon), findsNothing);
    });
  });

  testWidgets('ArtistStat muestra el valor y su etiqueta', (tester) async {
    await tester.pumpWidget(wrap(const Scaffold(
      body: Row(children: [ArtistStat(valor: '12', label: 'obras')]),
    )));

    expect(find.text('12'), findsOneWidget);
    expect(find.text('obras'), findsOneWidget);
  });

  group('FollowArtistButton', () {
    testWidgets('sin seguir muestra "Seguir" y responde al toque',
        (tester) async {
      var taps = 0;
      await tester.pumpWidget(wrap(Scaffold(
        body: FollowArtistButton(
            sigue: false, loading: false, onTap: () => taps++),
      )));

      expect(find.text('Seguir'), findsOneWidget);
      expect(find.byIcon(Icons.add_rounded), findsOneWidget);
      await tester.tap(find.text('Seguir'));
      expect(taps, 1);
    });

    testWidgets('siguiendo muestra "Siguiendo" con la marca', (tester) async {
      await tester.pumpWidget(wrap(Scaffold(
        body: FollowArtistButton(sigue: true, loading: false, onTap: () {}),
      )));

      expect(find.text('Siguiendo'), findsOneWidget);
      expect(find.byIcon(Icons.check_rounded), findsOneWidget);
    });

    testWidgets('mientras carga ignora los toques', (tester) async {
      var taps = 0;
      await tester.pumpWidget(wrap(Scaffold(
        body: FollowArtistButton(
            sigue: false, loading: true, onTap: () => taps++),
      )));

      await tester.tap(find.text('Seguir'));

      expect(taps, 0);
    });

    testWidgets('expone el estado en semántica', (tester) async {
      final handle = tester.ensureSemantics();
      await tester.pumpWidget(wrap(Scaffold(
        body: FollowArtistButton(sigue: true, loading: false, onTap: () {}),
      )));

      expect(find.bySemanticsLabel('Dejar de seguir'), findsOneWidget);
      handle.dispose();
    });
  });
}
