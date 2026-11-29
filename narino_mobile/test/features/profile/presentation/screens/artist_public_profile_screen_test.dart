import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:narino_cultura/core/providers/user_role_provider.dart';
import 'package:narino_cultura/features/artworks/domain/artwork_model.dart';
import 'package:narino_cultura/features/artworks/presentation/providers/artwork_provider.dart';
import 'package:narino_cultura/features/marketplace/presentation/providers/favorites_provider.dart';
import 'package:narino_cultura/features/profile/domain/profile_model.dart';
import 'package:narino_cultura/features/profile/presentation/providers/profile_provider.dart';
import 'package:narino_cultura/features/profile/presentation/screens/artist_public_profile_screen.dart';

import '../../../../support/profile_fake_notifier.dart';
import '../../../../support/profile_mock_repository.dart';
import '../../../../support/profile_pump.dart';
import '../../../../support/test_helpers.dart';

ProfileModel _perfil({
  String slug = 'ana',
  String nombre = 'Ana Díaz',
  bool verificado = false,
  int seguidores = 10,
  String? bio,
  String? ciudad,
  String disciplina = 'Pintura',
  Map<String, String> redes = const {},
  int obras = 4,
  int disponibles = 2,
}) =>
    ProfileModel(
      id: slug,
      userId: 'u-$slug',
      nombreArtistico: nombre,
      disciplina: disciplina,
      biografia: bio,
      seguidores: seguidores,
      siguiendo: 0,
      esSeguido: false,
      esVerificado: verificado,
      redesSociales: redes,
      totalObras: obras,
      obrasDisponibles: disponibles,
      ciudad: ciudad,
    );

void main() {
  late ProfileMockRepository repo;
  late List<MethodCall> lanzados;

  setUp(() {
    repo = ProfileMockRepository();
    lanzados = [];
    when(() => repo.getMyFollowing()).thenAnswer((_) async => []);
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
            const MethodChannel('plugins.flutter.io/url_launcher'), (call) async {
      lanzados.add(call);
      return true;
    });
  });

  tearDown(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
            const MethodChannel('plugins.flutter.io/url_launcher'), null);
  });

  Future<void> abrir(
    WidgetTester tester, {
    ProfileModel? perfil,
    Object? error,
    String? rol = 'comprador',
    ProfileModel? miPerfil,
    List<ArtworkModel> obras = const [],
    Future<List<ArtworkModel>>? obrasFuture,
    bool obrasFallan = false,
    bool settle = true,
    List<ProfileModel> seguidos = const [],
  }) async {
    when(() => repo.getMyFollowing()).thenAnswer((_) async => seguidos);
    if (error != null) {
      when(() => repo.getProfileById(any())).thenThrow(error);
    } else {
      when(() => repo.getProfileById(any()))
          .thenAnswer((_) async => perfil ?? _perfil());
    }
    await pumpProfilePushed(
      tester,
      const ArtistPublicProfileScreen(artistId: 'ana'),
      overrides: [
        profileRepositoryProvider.overrideWithValue(repo),
        myProfileProvider
            .overrideWith((_) => profileFakeNotifier(repo, profile: miPerfil)),
        favoritesProvider.overrideWith((_) => NoOpFavoritesNotifier()),
        currentUserRoleProvider.overrideWith((ref) async => rol),
        artistArtworksProvider.overrideWith((ref, slug) async {
          if (obrasFallan) throw 'boom';
          return obrasFuture != null ? await obrasFuture : obras;
        }),
      ],
      settle: settle,
    );
  }

  testWidgets('mientras carga muestra un indicador', (tester) async {
    final espera = Completer<ProfileModel>();
    when(() => repo.getProfileById(any())).thenAnswer((_) => espera.future);
    await pumpProfilePushed(
      tester,
      const ArtistPublicProfileScreen(artistId: 'ana'),
      overrides: [
        profileRepositoryProvider.overrideWithValue(repo),
        myProfileProvider.overrideWith((_) => profileFakeNotifier(repo)),
        currentUserRoleProvider.overrideWith((ref) async => null),
      ],
      settle: false,
    );

    expect(find.byType(CircularProgressIndicator), findsOneWidget);
    espera.complete(_perfil());
    await tester.pumpAndSettle();
  });

  testWidgets('con error ofrece reintentar y recarga el perfil',
      (tester) async {
    var llamadas = 0;
    when(() => repo.getProfileById(any())).thenAnswer((_) async {
      llamadas++;
      if (llamadas == 1) throw 'Artista no encontrado';
      return _perfil(nombre: 'Ana recuperada');
    });
    await pumpProfilePushed(
      tester,
      const ArtistPublicProfileScreen(artistId: 'ana'),
      overrides: [
        profileRepositoryProvider.overrideWithValue(repo),
        myProfileProvider.overrideWith((_) => profileFakeNotifier(repo)),
        favoritesProvider.overrideWith((_) => NoOpFavoritesNotifier()),
        currentUserRoleProvider.overrideWith((ref) async => null),
        artistArtworksProvider.overrideWith((ref, slug) async => []),
      ],
    );

    expect(find.text('No pudimos abrir este perfil'), findsOneWidget);
    expect(find.text('Artista no encontrado'), findsOneWidget);

    await tester.tap(find.text('Reintentar'));
    await tester.pumpAndSettle();

    expect(find.text('Ana recuperada'), findsOneWidget);
  });

  testWidgets('muestra nombre, disciplina, ciudad, biografía y contadores',
      (tester) async {
    await abrir(
      tester,
      perfil: _perfil(
          bio: '  Pinto el carnaval.  ',
          ciudad: 'Pasto',
          seguidores: 7,
          obras: 9,
          disponibles: 3),
    );

    expect(find.text('Ana Díaz'), findsOneWidget);
    expect(find.text('Pintura'), findsOneWidget);
    expect(find.text('Pasto'), findsOneWidget);
    expect(find.text('Sobre su arte'), findsOneWidget);
    expect(find.text('Pinto el carnaval.'), findsOneWidget);
    expect(find.text('7'), findsOneWidget);
    // Con obras cargadas (vacías) los contadores salen de la lista real.
    expect(find.text('0'), findsNWidgets(2));
    expect(find.text('Aún no hay obras'), findsOneWidget);
  });

  testWidgets('sin biografía ni redes no dibuja esas secciones',
      (tester) async {
    await abrir(tester, perfil: _perfil(disciplina: ''));

    expect(find.text('Sobre su arte'), findsNothing);
    expect(find.text('Instagram'), findsNothing);
  });

  testWidgets('el artista verificado muestra la insignia', (tester) async {
    final handle = tester.ensureSemantics();
    await abrir(tester, perfil: _perfil(verificado: true));

    expect(find.byIcon(Icons.verified_rounded), findsOneWidget);
    handle.dispose();
  });

  testWidgets('las obras del artista salen en la cuadrícula y se cuentan',
      (tester) async {
    await abrir(tester, obras: [
      testArtwork(id: 'a1', titulo: 'Luna', estado: 'disponible', precio: 5000),
      testArtwork(id: 'a2', titulo: 'Sol', estado: 'vendida'),
    ]);

    expect(find.text('Luna'), findsOneWidget);
    expect(find.text('Sol'), findsOneWidget);
    // 2 obras, 1 a la venta (según la lista real, no el contador del perfil).
    expect(find.text('2'), findsOneWidget);
    expect(find.text('1'), findsOneWidget);
  });

  testWidgets('mientras cargan las obras muestra un indicador', (tester) async {
    final espera = Completer<List<ArtworkModel>>();
    await abrir(tester, obrasFuture: espera.future, settle: false);

    expect(find.byType(CircularProgressIndicator), findsOneWidget);
    // Se usan los contadores del perfil mientras tanto.
    expect(find.text('4'), findsOneWidget);
    espera.complete([]);
    await tester.pumpAndSettle();
  });

  testWidgets('si fallan las obras muestra un aviso', (tester) async {
    await abrir(tester, obrasFallan: true);

    expect(find.text('No pudimos cargar sus obras.'), findsOneWidget);
  });

  testWidgets('las redes sociales abren el enlace en el navegador',
      (tester) async {
    await abrir(tester,
        perfil: _perfil(redes: {
          'instagram': 'https://instagram.com/ana',
          'website': 'https://ana.art',
          'facebook': ' ',
        }));

    expect(find.text('Instagram'), findsOneWidget);
    expect(find.text('Sitio web'), findsOneWidget);
    expect(find.text('Facebook'), findsNothing);

    await tester.tap(find.text('Instagram'));
    await tester.pump();

    expect(lanzados.single.method, 'launch');
    expect(lanzados.single.arguments['url'], 'https://instagram.com/ana');
  });

  group('seguir', () {
    testWidgets('sin sesión no hay botón de seguir', (tester) async {
      await abrir(tester, rol: null);

      expect(find.text('Seguir'), findsNothing);
      expect(find.text('Editar perfil'), findsNothing);
    });

    testWidgets('con sesión toca seguir: llama al servidor y suma un seguidor',
        (tester) async {
      when(() => repo.followArtist(any())).thenAnswer((_) async => _perfil());
      await abrir(tester, perfil: _perfil(seguidores: 10));

      expect(find.text('Seguir'), findsOneWidget);
      await tester.tap(find.text('Seguir'));
      await tester.pumpAndSettle();

      verify(() => repo.followArtist('ana')).called(1);
      expect(find.text('Siguiendo'), findsOneWidget);
      expect(find.text('11'), findsOneWidget);
    });

    testWidgets('si ya lo sigue (lista de seguidos) muestra "Siguiendo"',
        (tester) async {
      await abrir(tester, seguidos: [_perfil()]);

      expect(find.text('Siguiendo'), findsOneWidget);
    });

    testWidgets('un músico con el mismo id no cuenta como seguido',
        (tester) async {
      final musico = ProfileModel.fromJson({'slug': 'ana', '_tipo': 'musico'});
      await abrir(tester, seguidos: [musico]);

      expect(find.text('Seguir'), findsOneWidget);
    });

    testWidgets('si falla el servidor revierte y avisa', (tester) async {
      when(() => repo.followArtist(any())).thenThrow('Falló');
      await abrir(tester, perfil: _perfil(seguidores: 10));

      await tester.tap(find.text('Seguir'));
      await tester.pumpAndSettle();

      expect(find.text('No se pudo actualizar. Intenta de nuevo.'),
          findsOneWidget);
      expect(find.text('Seguir'), findsOneWidget);
      expect(find.text('10'), findsOneWidget);
    });

    testWidgets('el contador no baja de cero al dejar de seguir',
        (tester) async {
      when(() => repo.followArtist(any())).thenAnswer((_) async => _perfil());
      await abrir(tester, perfil: _perfil(seguidores: 0), seguidos: [_perfil()]);

      await tester.tap(find.text('Siguiendo'));
      await tester.pumpAndSettle();

      expect(find.text('Seguir'), findsOneWidget);
      expect(find.text('0'), findsWidgets);
    });
  });

  testWidgets('en su propio perfil ofrece "Editar perfil"', (tester) async {
    await abrir(tester, miPerfil: _perfil());

    expect(find.text('Seguir'), findsNothing);
    await tester.tap(find.text('Editar perfil'));
    await tester.pumpAndSettle();

    expect(find.text('RUTA /profile/edit'), findsOneWidget);
  });

  testWidgets('el botón volver regresa a la pantalla anterior',
      (tester) async {
    await abrir(tester);

    await tester.tap(find.byTooltip('Volver'));
    await tester.pumpAndSettle();

    expect(find.text('INICIO'), findsOneWidget);
  });
}
