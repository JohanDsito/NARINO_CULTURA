import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:narino_cultura/features/profile/domain/profile_model.dart';
import 'package:narino_cultura/features/profile/presentation/providers/profile_provider.dart';
import 'package:narino_cultura/features/profile/presentation/screens/following_screen.dart';
import 'package:narino_cultura/features/profile/presentation/screens/following_screen/following_tile.dart';

import '../../../../support/profile_mock_repository.dart';
import '../../../../support/profile_pump.dart';

ProfileModel _p(
  String id,
  String nombre, {
  String disciplina = '',
  bool musico = false,
  bool verificado = false,
  String? ciudad,
  String? foto,
}) =>
    ProfileModel(
      id: id,
      userId: 'u-$id',
      nombreArtistico: nombre,
      disciplina: disciplina,
      fotoUrl: foto,
      seguidores: 0,
      siguiendo: 0,
      esSeguido: true,
      esVerificado: verificado,
      redesSociales: const {},
      totalObras: 0,
      obrasDisponibles: 0,
      esMusico: musico,
      ciudad: ciudad,
    );

void main() {
  late ProfileMockRepository repo;

  setUp(() => repo = ProfileMockRepository());

  Future<void> abrir(WidgetTester tester, {bool settle = true}) async {
    await pumpProfileRouted(
      tester,
      const FollowingScreen(),
      overrides: [profileRepositoryProvider.overrideWithValue(repo)],
    );
    if (settle) {
      await tester.pumpAndSettle();
    } else {
      await tester.pump(const Duration(milliseconds: 100));
    }
  }

  testWidgets('mientras carga muestra un indicador', (tester) async {
    final espera = Completer<List<ProfileModel>>();
    when(() => repo.getMyFollowing()).thenAnswer((_) => espera.future);

    await abrir(tester, settle: false);

    expect(find.byType(CircularProgressIndicator), findsOneWidget);
    espera.complete([]);
    await tester.pumpAndSettle();
  });

  testWidgets('si falla ofrece reintentar y vuelve a pedir la lista',
      (tester) async {
    var llamadas = 0;
    when(() => repo.getMyFollowing()).thenAnswer((_) async {
      llamadas++;
      if (llamadas == 1) throw 'Sin red';
      return [_p('ana', 'Ana')];
    });

    await abrir(tester);
    expect(find.text('No pudimos cargar a quién sigues'), findsOneWidget);

    await tester.tap(find.text('Reintentar'));
    await tester.pumpAndSettle();

    expect(find.text('Ana'), findsOneWidget);
  });

  group('lista vacía', () {
    testWidgets('invita a explorar el catálogo', (tester) async {
      when(() => repo.getMyFollowing()).thenAnswer((_) async => []);

      await abrir(tester);

      expect(find.text('Todavía no sigues a nadie'), findsOneWidget);
      await tester.tap(find.text('Explorar el catálogo'));
      await tester.pumpAndSettle();
      expect(find.text('RUTA /catalog'), findsOneWidget);
    });

    testWidgets('invita a descubrir música', (tester) async {
      when(() => repo.getMyFollowing()).thenAnswer((_) async => []);

      await abrir(tester);
      await tester.tap(find.text('Descubrir música'));
      await tester.pumpAndSettle();

      expect(find.text('RUTA /musicians'), findsOneWidget);
    });
  });

  group('con seguidos', () {
    testWidgets('solo artistas: cuenta en singular o plural', (tester) async {
      when(() => repo.getMyFollowing())
          .thenAnswer((_) async => [_p('ana', 'Ana')]);
      await abrir(tester);
      expect(find.text('Sigues a 1 perfil'), findsOneWidget);
      expect(find.textContaining('Todos'), findsNothing);
    });

    testWidgets('varios del mismo tipo usan el plural', (tester) async {
      when(() => repo.getMyFollowing())
          .thenAnswer((_) async => [_p('a', 'A'), _p('b', 'B')]);
      await abrir(tester);

      expect(find.text('Sigues a 2 perfiles'), findsOneWidget);
    });

    testWidgets('mezcla de artistas y músicos permite filtrar',
        (tester) async {
      when(() => repo.getMyFollowing()).thenAnswer((_) async => [
            _p('ana', 'Ana', disciplina: 'Pintura'),
            _p('luis', 'Luis', musico: true),
            _p('eva', 'Eva', disciplina: 'Escultor'),
          ]);
      await abrir(tester);

      expect(find.text('Todos 3'), findsOneWidget);
      expect(find.text('Artistas 2'), findsOneWidget);
      expect(find.text('Música 1'), findsOneWidget);
      expect(find.byType(FollowingTile), findsNWidgets(3));

      await tester.tap(find.text('Artistas 2'));
      await tester.pumpAndSettle();
      expect(find.byType(FollowingTile), findsNWidgets(2));
      expect(find.text('Luis'), findsNothing);

      await tester.tap(find.text('Música 1'));
      await tester.pumpAndSettle();
      expect(find.byType(FollowingTile), findsOneWidget);
      expect(find.text('Luis'), findsOneWidget);

      await tester.tap(find.text('Todos 3'));
      await tester.pumpAndSettle();
      expect(find.byType(FollowingTile), findsNWidgets(3));
    });

    testWidgets('arrastrar hacia abajo recarga la lista', (tester) async {
      var llamadas = 0;
      when(() => repo.getMyFollowing()).thenAnswer((_) async {
        llamadas++;
        return [for (var i = 0; i < 15; i++) _p('a$i', 'Artista $i')];
      });
      await abrir(tester);
      final antes = llamadas;

      await tester.drag(find.byType(ListView), const Offset(0, 500));
      await tester.pump(const Duration(milliseconds: 500));
      await tester.pumpAndSettle();

      expect(llamadas, antes + 1);
    });
  });

  group('FollowingTile', () {
    Future<void> pump(WidgetTester tester, ProfileModel p) async {
      await pumpProfileRouted(
        tester,
        Scaffold(body: FollowingTile(perfil: p)),
      );
      await tester.pumpAndSettle();
    }

    testWidgets('artista con disciplina conocida muestra su etiqueta',
        (tester) async {
      await pump(
          tester,
          _p('ana', 'ana díaz',
              disciplina: 'Pintor', verificado: true, ciudad: 'Pasto'));

      expect(find.text('ana díaz'), findsOneWidget);
      expect(find.text('Pintura'), findsOneWidget);
      expect(find.text('Pasto'), findsOneWidget);
      expect(find.text('A'), findsOneWidget);
      expect(find.byIcon(Icons.verified_rounded), findsOneWidget);
      expect(find.byIcon(Icons.brush_outlined), findsOneWidget);
    });

    testWidgets('RF43: un perfil respaldado lleva la insignia de Corpocarnaval', (tester) async {
      final base = _p('ana', 'Ana', disciplina: 'Pintor');
      await pump(
          tester,
          ProfileModel(
            id: base.id,
            userId: base.userId,
            nombreArtistico: base.nombreArtistico,
            disciplina: base.disciplina,
            seguidores: 0,
            siguiendo: 0,
            esSeguido: false,
            esVerificado: false,
            redesSociales: const {},
            totalObras: 0,
            obrasDisponibles: 0,
            respaldado: true,
          ));
      expect(find.text('Respaldo de Corpocarnaval'), findsOneWidget);
    });

    testWidgets('disciplina desconocida se muestra tal cual', (tester) async {
      await pump(tester, _p('x', 'Xavi', disciplina: 'Danza'));

      expect(find.text('Danza'), findsOneWidget);
      expect(find.byIcon(Icons.palette_outlined), findsOneWidget);
    });

    testWidgets('sin disciplina dice "Artista"', (tester) async {
      await pump(tester, _p('x', 'Xavi'));

      expect(find.text('Artista'), findsOneWidget);
    });

    testWidgets('un músico dice "Música" y lleva a /musicians/<id>',
        (tester) async {
      await pump(tester, _p('los-andinos', 'Los Andinos', musico: true));

      expect(find.text('Música'), findsOneWidget);
      expect(find.byIcon(Icons.music_note_rounded), findsOneWidget);
      await tester.tap(find.text('Los Andinos'));
      await tester.pumpAndSettle();

      expect(find.text('RUTA /musicians/los-andinos'), findsOneWidget);
    });

    testWidgets('un artista lleva a /artistas/<id>', (tester) async {
      await pump(tester, _p('ana', 'Ana'));

      await tester.tap(find.text('Ana'));
      await tester.pumpAndSettle();

      expect(find.text('RUTA /artistas/ana'), findsOneWidget);
    });

    testWidgets('sin nombre usa "?" como inicial', (tester) async {
      await pump(tester, _p('x', ''));

      expect(find.text('?'), findsOneWidget);
    });

    testWidgets('con foto usa la imagen y no la inicial', (tester) async {
      await pump(tester, _p('x', 'Xavi', foto: 'http://x/f.png'));

      final avatar = tester.widget<CircleAvatar>(find.byType(CircleAvatar));
      expect(avatar.backgroundImage, isNotNull);
      expect(find.text('X'), findsNothing);
      expect(tester.takeException(), isNull);
    });

    testWidgets('expone nombre y tipo en semántica', (tester) async {
      final handle = tester.ensureSemantics();
      await pump(tester, _p('ana', 'Ana', disciplina: 'Pintor'));

      expect(find.bySemanticsLabel('Ana, Pintura'), findsOneWidget);
      handle.dispose();
    });
  });
}
