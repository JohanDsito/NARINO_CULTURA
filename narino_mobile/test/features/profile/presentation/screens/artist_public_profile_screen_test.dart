import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:narino_cultura/features/musicians/presentation/providers/musician_provider.dart';
import 'package:narino_cultura/features/musicians/presentation/providers/vistas_obra_provider.dart';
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
import '../../../../support/cobd_musicos.dart';

class _Contador extends ContadorVistasObra {
  _Contador(super.ref);

  final abiertas = <String>[];

  @override
  Future<void> contar(String obraId) async => abiertas.add(obraId);
}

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
  String tipo = 'INDIVIDUAL',
  bool respaldado = false,
  String telefono = '',
  List<String> servicios = const [],
  List<ColaboradorTaller> colaboradores = const [],
  String musicianSlug = '',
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
      tipoPerfil: tipo,
      respaldado: respaldado,
      telefonoContacto: telefono,
      servicios: servicios,
      colaboradores: colaboradores,
      musicianSlug: musicianSlug,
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
    List<Override> masOverrides = const [],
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
        ...masOverrides,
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

  group('quien también hace música', () {
    testWidgets('muestra sus obras de arte y debajo las musicales', (tester) async {
      await abrir(
        tester,
        perfil: _perfil(musicianSlug: 'ana-musica'),
        obras: [testArtwork(id: 'a1', titulo: 'Luna')],
        masOverrides: [
          musicianWorksProvider.overrideWith((ref, slug) async =>
              slug == 'ana-musica' ? [cobdObra(title: 'Canción del Galeras')] : []),
        ],
      );

      expect(find.text('Obras de arte'), findsOneWidget);
      expect(find.text('Luna'), findsOneWidget);
      expect(find.text('Obras musicales'), findsOneWidget);
      expect(find.text('Canción del Galeras'), findsOneWidget);
    });

    testWidgets('abrir el enlace de una obra musical cuenta la vista', (tester) async {
      late _Contador contador;
      await abrir(
        tester,
        perfil: _perfil(musicianSlug: 'ana-musica'),
        masOverrides: [
          musicianWorksProvider.overrideWith(
              (ref, slug) async => [cobdObra(id: 'w9', youtube: 'https://youtu.be/x')]),
          contadorVistasObraProvider.overrideWith((ref) => contador = _Contador(ref)),
        ],
      );

      await tester.ensureVisible(find.text('YouTube'));
      await tester.tap(find.text('YouTube'));
      await tester.pumpAndSettle();

      expect(contador.abiertas, ['w9']);
      expect(lanzados, isNotEmpty);
    });

    testWidgets('sin obras musicales no aparece esa sección', (tester) async {
      await abrir(
        tester,
        perfil: _perfil(musicianSlug: 'ana-musica'),
        masOverrides: [
          musicianWorksProvider.overrideWith((ref, slug) async => []),
        ],
      );

      expect(find.text('Obras de arte'), findsOneWidget);
      expect(find.text('Obras musicales'), findsNothing);
    });

    testWidgets('quien no hace música ve solo «Obras»', (tester) async {
      await abrir(tester);

      expect(find.text('Obras'), findsOneWidget);
      expect(find.text('Obras musicales'), findsNothing);
    });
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

    testWidgets('V-0035: el administrador no sigue a nadie: sin botón y sin pedir su lista de seguidos',
        (tester) async {
      await abrir(tester, rol: 'admin');

      expect(find.text('Seguir'), findsNothing);
      verifyNever(() => repo.getMyFollowing());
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

    testWidgets('V-0032: seguir al artista hace que las pantallas de músicos vuelvan a lo que dice el servidor',
        (tester) async {
      // Seguir al artista también sigue su perfil de músico en el servidor: lo cambiado antes en la sesión se olvida
      when(() => repo.followArtist(any())).thenAnswer((_) async => _perfil());
      final musicos = CobdRepoMusicos(musicos: [cobdMusico(slug: 'ana')]);
      await abrir(tester, masOverrides: [musicianRepositoryProvider.overrideWithValue(musicos)]);
      final contenedor = ProviderScope.containerOf(tester.element(find.byType(ArtistPublicProfileScreen)));
      await contenedor.read(seguidosProvider.notifier).alternar(cobdMusico(slug: 'ana'));
      expect(contenedor.read(seguidosProvider).cambios, {'ana': true});

      await tester.tap(find.text('Seguir'));
      await tester.pumpAndSettle();
      expect(contenedor.read(seguidosProvider).cambios, isEmpty);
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

  group('taller, contacto, oficios y respaldo (RF41 a RF43)', () {
    Future<void> verYTocar(WidgetTester tester, Finder f) async {
      await tester.scrollUntilVisible(f, 200, scrollable: find.byType(Scrollable).first);
      await tester.pumpAndSettle();
      await tester.tap(f);
      await tester.pumpAndSettle();
    }

    final taller = _perfil(
      tipo: 'TALLER',
      respaldado: true,
      telefono: '+57 (300) 123-4567',
      servicios: const ['Barniz de Pasto', 'Talla'],
      colaboradores: const [
        ColaboradorTaller(nombre: 'Rosa', oficio: 'Tejedora', artistaSlug: 'rosa-tejidos'),
        ColaboradorTaller(nombre: 'Luis', oficio: 'Carpintero'),
      ],
    );

    testWidgets('un taller respaldado muestra sus insignias, oficios y el teléfono publicado, sin correo (V-0035)',
        (tester) async {
      await abrir(tester, perfil: taller);
      expect(find.text('Taller o agrupación'), findsOneWidget);
      expect(find.text('Respaldo de Corpocarnaval'), findsOneWidget);
      expect(find.text('Barniz de Pasto'), findsOneWidget);
      expect(find.byIcon(Icons.mail_outline_rounded), findsNothing);

      await verYTocar(tester, find.text('+57 (300) 123-4567'));
      // Solo dígitos y +
      expect(lanzados.last.arguments['url'], 'tel:+573001234567');
    });

    testWidgets('quien tiene perfil lleva a él; quien no, no se puede tocar', (tester) async {
      await abrir(tester, perfil: taller);
      await tester.scrollUntilVisible(find.text('Luis'), 200, scrollable: find.byType(Scrollable).first);
      final luis = tester.widget<ListTile>(find.ancestor(of: find.text('Luis'), matching: find.byType(ListTile)));
      expect(luis.onTap, isNull);
      expect(find.text('Colaboradores del taller'), findsOneWidget);

      await verYTocar(tester, find.text('Rosa'));
      expect(find.text('RUTA /artistas/rosa-tejidos'), findsOneWidget);
    });

    testWidgets('si no se puede abrir la llamada, lo dice', (tester) async {
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(
          const MethodChannel('plugins.flutter.io/url_launcher'), (call) async => false);
      await abrir(tester, perfil: taller);
      await verYTocar(tester, find.text('+57 (300) 123-4567'));
      expect(find.text('No se pudo abrir la llamada.'), findsOneWidget);
    });

    testWidgets('solo con teléfono sale la llamada; un teléfono sin dígitos no se ofrece', (tester) async {
      await abrir(tester, perfil: _perfil(telefono: '3001234567'));
      await tester.scrollUntilVisible(find.text('Contacto'), 200, scrollable: find.byType(Scrollable).first);
      expect(find.byIcon(Icons.mail_outline_rounded), findsNothing);
      expect(find.text('3001234567'), findsOneWidget);

      await abrir(tester, perfil: _perfil(telefono: 'sin número'));
      await tester.scrollUntilVisible(find.text('Contacto'), 200, scrollable: find.byType(Scrollable).first);
      expect(find.text('sin número'), findsNothing);
    });

    testWidgets('un creador individual sin esos datos no muestra nada de eso', (tester) async {
      await abrir(tester,
          perfil: _perfil(colaboradores: const [ColaboradorTaller(nombre: 'Rosa', oficio: 'Tejedora')]));
      expect(find.text('Taller o agrupación'), findsNothing);
      expect(find.text('Respaldo de Corpocarnaval'), findsNothing);
      expect(find.text('Oficios y servicios'), findsNothing);
      expect(find.text('Contacto'), findsNothing);
      expect(find.text('Colaboradores del taller'), findsNothing);
    });
  });
}

