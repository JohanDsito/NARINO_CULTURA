import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:narino_cultura/features/musicians/domain/musician_review_model.dart';
import 'package:narino_cultura/features/musicians/presentation/screens/musician_detail_screen/musician_tabs_delegate.dart';
import 'package:narino_cultura/features/musicians/presentation/widgets/musica_ui.dart';

import '../../../support/cobd_harness.dart';
import '../../../support/cobd_musicos.dart';

void main() {
  group('MusicianReviewModel', () {
    test('toma el nombre del revisor de name, username o email', () {
      MusicianReviewModel con(Map<String, dynamic> reviewer) =>
          MusicianReviewModel.fromJson({'id': '1', 'rating': 4, 'reviewer': reviewer});
      expect(con({'name': 'Ana', 'username': 'u'}).reviewerName, 'Ana');
      expect(con({'username': 'ana_u'}).reviewerName, 'ana_u');
      expect(con({'email': 'a@a.co'}).reviewerName, 'a@a.co');
      expect(con({}).reviewerName, '');
      expect(con({'avatar_url': 'https://x/a.png'}).reviewerAvatar,
          'https://x/a.png');
      expect(con({'photo_url': 'https://x/p.png'}).reviewerAvatar,
          'https://x/p.png');
    });

    test('sin objeto reviewer usa reviewer_name y reviewer_avatar', () {
      final r = MusicianReviewModel.fromJson({
        'id': '2',
        'rating': '3',
        'reviewer_name': 'Luis',
        'reviewer_avatar': 'https://x/l.png',
        'comentario': 'Bien',
      });
      expect(r.reviewerName, 'Luis');
      expect(r.reviewerAvatar, 'https://x/l.png');
      expect(r.rating, 3);
      expect(r.comment, 'Bien');
    });

    test('sin nada usa valores vacíos', () {
      final r = MusicianReviewModel.fromJson({});
      expect(r.id, '');
      expect(r.reviewerName, '');
      expect(r.rating, 0);
      expect(r.comment, isNull);
    });
  });

  test('el delegado de pestañas nunca se reconstruye', () {
    const d = MusicianTabsDelegate();
    expect(d.shouldRebuild(const MusicianTabsDelegate()), isFalse);
    expect(d.minExtent, d.maxExtent);
  });

  group('MusicoAvatar', () {
    testWidgets('sin foto muestra la inicial; sin nombre, una nota',
        (tester) async {
      await tester.pumpWidget(cobdApp(Scaffold(
        body: Column(children: [
          MusicoAvatar(musician: cobdMusico(name: 'ándrea')),
          MusicoAvatar(musician: cobdMusico(name: '')),
        ]),
      )));
      expect(find.text('Á'), findsOneWidget);
      expect(find.text('♪'), findsOneWidget);
    });

    testWidgets('con foto usa la imagen de red y no la inicial',
        (tester) async {
      await tester.pumpWidget(cobdApp(Scaffold(
        body: MusicoAvatar(
            musician: cobdMusico(name: 'Ana', photoUrl: 'https://cdn.test/a.jpg'),
            radius: 30),
      )));
      final avatar = tester.widget<CircleAvatar>(find.byType(CircleAvatar));
      expect(avatar.backgroundImage, isA<CachedNetworkImageProvider>());
      expect(find.text('A'), findsNothing);
    });

    testWidgets('un perfil verificado dibuja el anillo de serpentina',
        (tester) async {
      await tester.pumpWidget(cobdApp(Scaffold(
        body: MusicoAvatar(musician: cobdMusico(verified: true)),
      )));
      final deco = tester.widget<Container>(find.byType(Container).first).decoration
          as BoxDecoration;
      expect(deco.gradient, isA<SweepGradient>());
    });
  });

  group('PortadaMusical', () {
    testWidgets('sin URL muestra el ícono de respaldo', (tester) async {
      await tester.pumpWidget(cobdApp(const Scaffold(
          body: SizedBox(width: 80, height: 80, child: PortadaMusical(url: '')))));
      expect(find.byIcon(Icons.music_note_rounded), findsOneWidget);
      expect(find.byType(CachedNetworkImage), findsNothing);
    });

    testWidgets('con URL pide la imagen y usa el respaldo mientras carga o '
        'si falla', (tester) async {
      await tester.pumpWidget(cobdApp(const Scaffold(
          body: SizedBox(
              width: 80,
              height: 80,
              child: PortadaMusical(
                  url: 'https://cdn.test/p.jpg', icon: Icons.graphic_eq_rounded)))));
      final img = tester.widget<CachedNetworkImage>(find.byType(CachedNetworkImage));
      final ctx = tester.element(find.byType(CachedNetworkImage));
      expect(img.placeholder!(ctx, img.imageUrl), isA<DecoratedBox>());
      expect(img.errorWidget!(ctx, img.imageUrl, 'e'), isA<DecoratedBox>());
    });
  });

  group('Estrellas', () {
    testWidgets('dibuja llenas, media y vacías según el valor', (tester) async {
      await tester.pumpWidget(cobdApp(const Scaffold(body: Estrellas(valor: 2.5))));
      expect(find.byIcon(Icons.star_rounded), findsNWidgets(2));
      expect(find.byIcon(Icons.star_half_rounded), findsOneWidget);
      expect(find.byIcon(Icons.star_outline_rounded), findsNWidgets(2));
    });
  });
}
