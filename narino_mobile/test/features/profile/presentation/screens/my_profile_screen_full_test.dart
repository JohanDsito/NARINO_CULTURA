import 'dart:async';

import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:narino_cultura/core/providers/theme_provider.dart';
import 'package:narino_cultura/core/providers/user_role_provider.dart';
import 'package:narino_cultura/features/auth/data/auth_repository.dart';
import 'package:narino_cultura/features/auth/presentation/providers/auth_provider.dart';
import 'package:narino_cultura/features/marketplace/presentation/providers/favorites_provider.dart';
import 'package:narino_cultura/features/musicians/presentation/providers/musician_provider.dart';
import 'package:narino_cultura/features/notifications/presentation/providers/push_controller.dart';
import 'package:narino_cultura/features/notifications/presentation/providers/push_provider.dart';
import 'package:narino_cultura/features/profile/domain/profile_model.dart';
import 'package:narino_cultura/features/profile/domain/profile_state.dart';
import 'package:narino_cultura/features/profile/presentation/providers/profile_provider.dart';
import 'package:narino_cultura/features/profile/presentation/screens/my_profile_screen.dart';

import '../../../../support/profile_fake_notifier.dart';
import '../../../../support/profile_fake_secure_storage.dart';
import '../../../../support/profile_mock_repository.dart';
import '../../../../support/profile_pump.dart';
import '../../../../support/test_helpers.dart';

class _MockAuth extends Mock implements AuthRepository {}

class _MockPush extends Mock implements PushController {}

ProfileModel _perfil({
  String disciplina = 'Pintura',
  bool verificado = true,
  Map<String, String> redes = const {},
  String correo = '',
  String telefono = '',
  String? foto,
}) =>
    ProfileModel(
      id: 'ana',
      userId: 'u1',
      nombreArtistico: 'Ana Díaz',
      disciplina: disciplina,
      fotoUrl: foto,
      seguidores: 12,
      siguiendo: 0,
      esSeguido: false,
      esVerificado: verificado,
      // V-0035: «Mi perfil» muestra lo de la cuenta, publicado o no
      redesSociales: const {},
      cuenta: ContactoCuenta(enlaces: redes, correo: correo, telefono: telefono),
      totalObras: 7,
      obrasDisponibles: 3,
    );

void main() {
  late ProfileMockRepository repo;
  late _MockAuth auth;
  late _MockPush push;
  late List<MethodCall> lanzados;
  late ProfileFakeNotifier notifier;

  setUpAll(() {
    TestWidgetsFlutterBinding.ensureInitialized();
    ensureApiClientInitialized();
    installProfileFakeSecureStorage();
  });

  setUp(() {
    repo = ProfileMockRepository();
    auth = _MockAuth();
    lanzados = [];
    when(() => auth.logout()).thenAnswer((_) async {});
    push = _MockPush();
    when(() => push.alSalir()).thenAnswer((_) async {});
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
    String? rol = 'artista',
    ProfileStatus status = ProfileStatus.success,
    AsyncValue<String?> slugMusico = const AsyncValue.data(null),
    bool settle = true,
    Future<String?>? slugEspera,
    Size alto = const Size(800, 3200),
  }) async {
    await pumpProfileRouted(
      tester,
      const MyProfileScreen(),
      size: alto,
      overrides: [
        myProfileProvider.overrideWith((_) =>
            notifier = profileFakeNotifier(repo, profile: perfil, status: status)),
        favoritesProvider.overrideWith((_) => NoOpFavoritesNotifier()),
        currentUserRoleProvider.overrideWith((ref) async => rol),
        authRepositoryProvider.overrideWithValue(auth),
        pushControllerProvider.overrideWithValue(push),
        myMusicianSlugProvider.overrideWith((ref) async {
          if (slugEspera != null) return slugEspera;
          if (slugMusico.hasError) throw slugMusico.error!;
          return slugMusico.value;
        }),
      ],
    );
    if (settle) {
      await tester.pumpAndSettle();
    } else {
      await tester.pump(const Duration(milliseconds: 100));
    }
  }

  Future<void> irA(WidgetTester tester, String texto) async {
    await tester.tap(find.text(texto));
    await tester.pumpAndSettle();
  }

  testWidgets('pide cargar el perfil al abrirse', (tester) async {
    await abrir(tester, perfil: _perfil());

    expect(notifier.loadMyProfileCalls, 1);
  });

  testWidgets('mientras carga sin perfil muestra un indicador', (tester) async {
    await abrir(tester,
        status: ProfileStatus.loading, rol: null, settle: false);

    expect(find.byType(CircularProgressIndicator), findsOneWidget);
    expect(find.text('Perfil'), findsNothing);
  });

  group('tarjeta de resumen', () {
    testWidgets('muestra nombre, rol, disciplina y contadores',
        (tester) async {
      await abrir(tester, perfil: _perfil());

      expect(find.text('Ana Díaz'), findsOneWidget);
      expect(find.text('Artista'), findsOneWidget);
      expect(find.text('Pintura'), findsWidgets);
      expect(find.text('12'), findsOneWidget);
      expect(find.text('7'), findsOneWidget);
      expect(find.byIcon(Icons.verified_rounded), findsOneWidget);
    });

    final roles = <String?, String>{
      'gestor': 'Gestor cultural',
      'admin': 'Administrador',
      'comprador': 'Comprador',
      null: 'Visitante',
    };
    roles.forEach((rol, etiqueta) {
      testWidgets('rol ${rol ?? 'sin sesión'} se etiqueta "$etiqueta"',
          (tester) async {
        await abrir(tester, perfil: _perfil(), rol: rol);

        expect(find.text(etiqueta), findsOneWidget);
      });
    });

    testWidgets('con foto de perfil la usa en lugar de la inicial',
        (tester) async {
      await abrir(tester,
          perfil: _perfil(foto: 'http://x/ana.png'), settle: false);

      final avatar = tester.widget<CircleAvatar>(find.byType(CircleAvatar));
      expect(avatar.backgroundImage, isA<CachedNetworkImageProvider>());
      expect(find.text('A'), findsNothing);
      expect(tester.takeException(), isNull);
    });

    testWidgets('sin perfil usa "Tu perfil" y ceros', (tester) async {
      await abrir(tester, perfil: null, rol: 'comprador');

      expect(find.text('Tu perfil'), findsOneWidget);
      expect(find.text('T'), findsOneWidget);
    });

    testWidgets('"Editar perfil" abre la edición', (tester) async {
      await abrir(tester, perfil: _perfil());

      await irA(tester, 'Editar perfil');

      expect(find.text('RUTA /profile/edit'), findsOneWidget);
    });

    testWidgets('"Ver público" abre el perfil público del artista',
        (tester) async {
      await abrir(tester, perfil: _perfil());

      await irA(tester, 'Ver público');

      expect(find.text('RUTA /artistas/ana'), findsOneWidget);
    });

    testWidgets('"Ver público" del músico abre su perfil musical',
        (tester) async {
      await abrir(tester,
          perfil: _perfil(disciplina: 'Música'),
          slugMusico: const AsyncValue.data('ana-musica'));

      await irA(tester, 'Ver público');

      expect(find.text('RUTA /musicians/ana-musica'), findsOneWidget);
    });

    testWidgets(
        '"Ver público" del músico sin perfil musical abre el de artista',
        (tester) async {
      await abrir(tester, perfil: _perfil(disciplina: 'Música'));

      await irA(tester, 'Ver público');

      expect(find.text('RUTA /artistas/ana'), findsOneWidget);
    });

    testWidgets('quien no es artista no ve "Ver público"', (tester) async {
      await abrir(tester, perfil: _perfil(), rol: 'comprador');

      expect(find.text('Ver público'), findsNothing);
    });

    testWidgets('el contador de obras lleva a Mis obras (solo artista)',
        (tester) async {
      await abrir(tester, perfil: _perfil());

      await irA(tester, 'Obras');

      expect(find.text('RUTA /profile/my-artworks'), findsOneWidget);
    });

    testWidgets('el contador de obras no navega si no es artista',
        (tester) async {
      await abrir(tester, perfil: _perfil(), rol: 'comprador');

      await tester.tap(find.text('Obras'));
      await tester.pumpAndSettle();

      expect(find.textContaining('RUTA'), findsNothing);
    });

    testWidgets('el contador de favoritos lleva a los favoritos',
        (tester) async {
      await abrir(tester, perfil: _perfil());

      await irA(tester, 'Favoritos');

      expect(find.text('RUTA /marketplace/favorites'), findsOneWidget);
    });
  });

  testWidgets('avisa cuando el correo no está verificado', (tester) async {
    await abrir(tester, perfil: _perfil(verificado: false));

    expect(find.textContaining('Tu correo aún no está verificado'),
        findsOneWidget);
  });

  testWidgets('con el correo verificado no hay aviso', (tester) async {
    await abrir(tester, perfil: _perfil());

    expect(find.textContaining('aún no está verificado'), findsNothing);
  });

  group('mi contacto (V-0035)', () {
    testWidgets('muestra el correo, el teléfono y los enlaces de la cuenta; los enlaces abren el navegador',
        (tester) async {
      await abrir(
        tester,
        perfil: _perfil(
          correo: 'ana@narino.co',
          telefono: '3001234567',
          redes: {
            'instagram': 'https://instagram.com/ana',
            'website': 'http://ana.art',
            'tiktok': 'https://tiktok.com/@ana',
            'facebook': 'https://fb.com/ana',
            'youtube': 'https://youtube.com/@ana',
            'vacia': '  ',
          },
        ),
      );

      expect(find.text('MI CONTACTO'), findsOneWidget);
      expect(find.text('ana@narino.co'), findsOneWidget);
      expect(find.text('3001234567'), findsOneWidget);
      expect(find.text('instagram.com/ana'), findsOneWidget);
      expect(find.text('ana.art'), findsOneWidget);
      expect(find.text('Sitio web'), findsOneWidget);
      expect(find.text('TikTok'), findsOneWidget);
      expect(find.text('Facebook'), findsOneWidget);
      expect(find.text('YouTube'), findsOneWidget);
      expect(find.byIcon(Icons.smart_display_outlined), findsOneWidget);

      await tester.ensureVisible(find.text('Instagram'));
      await tester.tap(find.text('Instagram'));
      await tester.pump();
      expect(lanzados.single.arguments['url'], 'https://instagram.com/ana');
    });

    testWidgets('el correo y el teléfono llevan a editar el perfil', (tester) async {
      await abrir(tester, perfil: _perfil(correo: 'ana@narino.co', telefono: '3001234567'));
      await tester.ensureVisible(find.text('ana@narino.co'));
      await tester.tap(find.text('ana@narino.co'));
      await tester.pumpAndSettle();
      expect(find.text('RUTA /profile/edit'), findsOneWidget);
    });

    testWidgets('el teléfono también lleva a editar el perfil', (tester) async {
      await abrir(tester, perfil: _perfil(telefono: '3001234567'));
      await tester.ensureVisible(find.text('3001234567'));
      await tester.tap(find.text('3001234567'));
      await tester.pumpAndSettle();
      expect(find.text('RUTA /profile/edit'), findsOneWidget);
    });

    testWidgets('sin correo, teléfono ni enlaces no aparece la sección', (tester) async {
      await abrir(tester, perfil: _perfil());

      expect(find.text('MI CONTACTO'), findsNothing);
    });
  });

  group('mi contenido (artista)', () {
    testWidgets('un comprador no ve la sección', (tester) async {
      await abrir(tester, perfil: _perfil(), rol: 'comprador');

      expect(find.text('MI CONTENIDO'), findsNothing);
      expect(find.text('Mis ventas'), findsNothing);
    });

    testWidgets('Mis obras, Mis ventas y Mis estadísticas navegan',
        (tester) async {
      await abrir(tester, perfil: _perfil());

      await irA(tester, 'Mis obras');
      expect(find.text('RUTA /profile/my-artworks'), findsOneWidget);
    });

    testWidgets('«Fotos y videos» lleva a /profile/portfolio', (tester) async {
      await abrir(tester, perfil: _perfil());

      await irA(tester, 'Fotos y videos');

      expect(find.text('RUTA /profile/portfolio'), findsOneWidget);
    });

    testWidgets('Mis ventas lleva a /marketplace/sales', (tester) async {
      await abrir(tester, perfil: _perfil());

      await irA(tester, 'Mis ventas');

      expect(find.text('RUTA /marketplace/sales'), findsOneWidget);
    });

    testWidgets('Mis estadísticas lleva a /profile/stats', (tester) async {
      await abrir(tester, perfil: _perfil());

      await irA(tester, 'Mis estadísticas');

      expect(find.text('RUTA /profile/stats'), findsOneWidget);
    });

    testWidgets('sin disciplina no hay estadísticas', (tester) async {
      await abrir(tester, perfil: _perfil(disciplina: ''));

      expect(find.text('Mis estadísticas'), findsNothing);
    });

    testWidgets(
        'V-0035: el administrador no ve la sección de artista (obras, ventas, '
        'estadísticas)', (tester) async {
      await abrir(tester, perfil: _perfil(), rol: 'admin');

      expect(find.text('Mis obras'), findsNothing);
      expect(find.text('Mis ventas'), findsNothing);
      expect(find.text('Mis estadísticas'), findsNothing);
    });

    testWidgets('el portafolio ya no se ofrece en el menú', (tester) async {
      await abrir(tester, perfil: _perfil());

      expect(find.text('Mi portafolio'), findsNothing);
      expect(find.text('Mis obras'), findsOneWidget);
    });

    group('músico', () {
      testWidgets('no ve "Mis obras" y sí la sección "Mi música"',
          (tester) async {
        await abrir(tester, perfil: _perfil(disciplina: 'Música'));

        expect(find.text('Mis obras'), findsNothing);
        expect(find.text('MI MÚSICA'), findsOneWidget);
        expect(find.text('Completar perfil musical'), findsOneWidget);
      });

      testWidgets('sin perfil musical invita a completarlo', (tester) async {
        await abrir(tester, perfil: _perfil(disciplina: 'Música'));

        await irA(tester, 'Completar perfil musical');

        expect(find.text('RUTA /artistic-profile'), findsOneWidget);
      });

      testWidgets('con perfil musical abre /musicians/<slug>', (tester) async {
        await abrir(tester,
            perfil: _perfil(disciplina: 'Música'),
            slugMusico: const AsyncValue.data('los-andinos'));

        await irA(tester, 'Mi perfil de músico');

        expect(find.text('RUTA /musicians/los-andinos'), findsOneWidget);
      });

      testWidgets('mientras consulta muestra "Cargando…"', (tester) async {
        final espera = Completer<String?>();
        await abrir(tester,
            perfil: _perfil(disciplina: 'Música'),
            slugEspera: espera.future,
            settle: false);

        expect(find.text('Cargando…'), findsOneWidget);
        // Tocar mientras carga no hace nada.
        await tester.tap(find.text('Mi perfil de músico'));
        await tester.pump();
        expect(find.textContaining('RUTA'), findsNothing);
        espera.complete(null);
        await tester.pumpAndSettle();
        expect(find.text('Completar perfil musical'), findsOneWidget);
      });

      testWidgets('si falla la consulta permite reintentar', (tester) async {
        await abrir(tester,
            perfil: _perfil(disciplina: 'Música'),
            slugMusico: const AsyncValue.error('Falló', StackTrace.empty));

        expect(find.text('Toca para reintentar'), findsOneWidget);
        await tester.tap(find.text('Mi perfil de músico'));
        await tester.pumpAndSettle();

        expect(find.text('Toca para reintentar'), findsOneWidget);
      });
    });
  });

  group('compras y actividad', () {
    final destinos = <String, String>{
      'Mis compras': '/marketplace/purchases',
      'Mis direcciones': '/profile/addresses',
      'Mis favoritos': '/marketplace/favorites',
      'Siguiendo': '/profile/following',
      'Mis subastas': '/auctions/history',
    };
    destinos.forEach((titulo, ruta) {
      testWidgets('"$titulo" lleva a $ruta', (tester) async {
        await abrir(tester, perfil: _perfil(), rol: 'comprador');

        await irA(tester, titulo);

        expect(find.text('RUTA $ruta'), findsOneWidget);
      });
    });
  });

  group('configuración', () {
    final destinos = <String, String>{
      'Privacidad': '/profile/privacy',
      // V-0037 (G)
      'Términos y condiciones': '/terminos',
      'Cambiar contraseña': '/profile/password',
      'Eliminar cuenta': '/profile/delete-account',
    };
    destinos.forEach((titulo, ruta) {
      testWidgets('"$titulo" lleva a $ruta', (tester) async {
        await abrir(tester, perfil: _perfil(), rol: 'comprador');

        await irA(tester, titulo);

        expect(find.text('RUTA $ruta'), findsOneWidget);
      });
    });

    testWidgets('no ofrece lo que el servidor no tiene', (tester) async {
      await abrir(tester, perfil: _perfil(), rol: 'comprador');

      expect(find.text('Cambiar correo'), findsNothing);
      expect(find.text('Sesiones activas'), findsNothing);
      expect(find.text('Avisos de eventos'), findsNothing);
    });

    testWidgets('el selector de apariencia cambia el tema', (tester) async {
      await abrir(tester, perfil: _perfil(), rol: 'comprador');
      final container =
          ProviderScope.containerOf(tester.element(find.byType(MyProfileScreen)));

      await tester.tap(find.byTooltip('Claro'));
      await tester.pumpAndSettle();
      expect(container.read(themeModeProvider), ThemeMode.light);

      await tester.tap(find.byTooltip('Como el sistema'));
      await tester.pumpAndSettle();
      expect(container.read(themeModeProvider), ThemeMode.system);

      await tester.tap(find.byTooltip('Oscuro'));
      await tester.pumpAndSettle();
      expect(container.read(themeModeProvider), ThemeMode.dark);
    });

    testWidgets('el botón del encabezado alterna claro y oscuro',
        (tester) async {
      await abrir(tester, perfil: _perfil(), rol: 'comprador');
      final container =
          ProviderScope.containerOf(tester.element(find.byType(MyProfileScreen)));

      // El tema por defecto de la prueba es claro: ofrece pasar a oscuro.
      await tester.tap(find.byTooltip('Cambiar a modo oscuro'));
      await tester.pumpAndSettle();

      expect(container.read(themeModeProvider), ThemeMode.dark);
    });
  });

  group('cerrar sesión', () {
    testWidgets('cancelar no cierra la sesión', (tester) async {
      await abrir(tester, perfil: _perfil());

      await tester.tap(find.text('Cerrar sesión'));
      await tester.pumpAndSettle();
      expect(find.text('¿Cerrar sesión?'), findsOneWidget);
      await tester.tap(find.text('Cancelar'));
      await tester.pumpAndSettle();

      verifyNever(() => auth.logout());
      expect(find.text('RUTA /login'), findsNothing);
    });

    testWidgets('confirmar cierra la sesión y lleva a /login', (tester) async {
      await abrir(tester, perfil: _perfil());

      await tester.tap(find.text('Cerrar sesión'));
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(FilledButton, 'Cerrar sesión'));
      await tester.pumpAndSettle();

      // El celular se quita del push antes de cerrar la sesión, mientras todavía es válida
      verifyInOrder([() => push.alSalir(), () => auth.logout()]);
      expect(find.text('RUTA /login'), findsOneWidget);
    });

    testWidgets('aunque falle el servidor igual sale a /login', (tester) async {
      when(() => auth.logout()).thenThrow('sin red');
      await abrir(tester, perfil: _perfil());

      await tester.tap(find.text('Cerrar sesión'));
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(FilledButton, 'Cerrar sesión'));
      await tester.pumpAndSettle();

      expect(find.text('RUTA /login'), findsOneWidget);
    });
  });

  testWidgets('arrastrar hacia abajo recarga el perfil', (tester) async {
    await abrir(tester, perfil: _perfil(), alto: const Size(800, 700));
    final antes = notifier.loadMyProfileCalls;

    await tester.drag(find.byType(ListView), const Offset(0, 500));
    await tester.pump(const Duration(milliseconds: 500));
    await tester.pumpAndSettle();

    expect(notifier.loadMyProfileCalls, antes + 1);
  });
}
