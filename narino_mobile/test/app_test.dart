import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:mocktail/mocktail.dart';
import 'package:narino_cultura/app.dart';
import 'package:narino_cultura/core/constants/app_constants.dart';
import 'package:narino_cultura/core/network/api_error.dart';
import 'package:narino_cultura/core/network/connectivity_provider.dart';
import 'package:narino_cultura/core/network/session_expiry.dart';
import 'package:narino_cultura/core/providers/theme_provider.dart';
import 'package:narino_cultura/core/push/aviso_push.dart';
import 'package:narino_cultura/core/router/app_router.dart';
import 'package:narino_cultura/core/theme/app_theme.dart';
import 'package:narino_cultura/core/providers/user_role_provider.dart';
import 'package:narino_cultura/features/artworks/domain/artwork_model.dart';
import 'package:narino_cultura/features/artworks/presentation/providers/artwork_provider.dart';
import 'package:narino_cultura/features/auth/data/auth_repository.dart';
import 'package:narino_cultura/features/auth/domain/user_model.dart';
import 'package:narino_cultura/features/auth/presentation/providers/auth_provider.dart';
import 'package:narino_cultura/features/marketplace/data/marketplace_repository.dart';
import 'package:narino_cultura/features/marketplace/presentation/providers/cart_provider.dart';
import 'package:narino_cultura/features/marketplace/presentation/providers/favorites_provider.dart';
import 'package:narino_cultura/features/notifications/data/notifications_service.dart';
import 'package:narino_cultura/features/notifications/presentation/providers/notifications_provider.dart';
import 'package:narino_cultura/features/notifications/presentation/providers/push_provider.dart';
import 'package:narino_cultura/features/pilot/presentation/providers/pilot_provider.dart';

import 'support/mensajeria_falsa.dart';
import 'support/pilot_falso.dart';
import 'support/profile_fake_secure_storage.dart';
import 'support/test_helpers.dart';
import 'package:narino_cultura/core/router/permisos_de_ruta.dart';

class _MockMarketplaceRepo extends Mock implements MarketplaceRepository {}

class _MockAuthRepo extends Mock implements AuthRepository {}

class _MockAvisos extends Mock implements NotificationsService {}

/// Un JWT con el rol y el id (la firma no se revisa en la app).
String _jwt(String rol, String id) =>
    'x.${base64Url.encode(utf8.encode(jsonEncode({'role': rol, 'user_id': id}))).replaceAll('=', '')}.y';

/// Catálogo que falla mientras [online] sea `false` y responde al volver.
class _CatalogoRepo extends FakeArtworkRepository {
  bool online = false;

  @override
  Future<({List<ArtworkModel> artworks, int total})> getCatalog({
    String? search,
    String? categoria,
    String? tecnica,
    double? precioMin,
    double? precioMax,
    String ordenarPor = 'fecha',
    int page = 1,
  }) async {
    if (!online) throw ApiError.sinConexion;
    return (artworks: [testArtwork(id: '1')], total: 1);
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late _MockMarketplaceRepo mercado;
  late _CatalogoRepo catalogo;
  late StreamController<bool> red;
  late Map<String, String> almacen;
  late PilotServiceFalso piloto;
  late ProviderContainer container;
  late _MockAuthRepo auth;
  late MensajeriaFalsa mensajeria;
  late _MockAvisos avisos;

  setUp(() {
    avisos = _MockAvisos();
    when(() => avisos.list()).thenAnswer((_) async => []);
    when(() => avisos.unreadCount()).thenAnswer((_) async => 0);
    when(() => avisos.markRead(any())).thenAnswer((_) async {});
    when(() => avisos.registrarCelular(any())).thenAnswer((_) async {});
    when(() => avisos.quitarCelular(any())).thenAnswer((_) async {});
    almacen = installProfileFakeSecureStorage();
    mercado = _MockMarketplaceRepo();
    catalogo = _CatalogoRepo();
    auth = _MockAuthRepo();
    red = StreamController<bool>();
    when(() => mercado.getFavorites()).thenAnswer((_) async => []);
  });

  tearDown(() {
    red.close(); // no se espera: el future termina cuando se cierra el último oyente
    mensajeria.cerrar();
  });

  /// [inicial] es el aviso que abrió la app. La mensajería falsa se crea aquí, dentro de la prueba: sus streams
  /// quedan en el tiempo simulado de testWidgets (creados en setUp, sus futuros solo terminan al acabar la prueba).
  Future<void> montar(WidgetTester tester, {AvisoPush? inicial}) async {
    mensajeria = MensajeriaFalsa(inicial: inicial);
    piloto = PilotServiceFalso();
    final router = GoRouter(routes: [
      GoRoute(
        path: '/',
        builder: (_, __) => const Scaffold(body: Text('PANTALLA DE PRUEBA')),
      ),
      GoRoute(path: '/events/:id', builder: (_, s) => Text('EVENTO ${s.pathParameters['id']}')),
      GoRoute(path: '/notifications', builder: (_, __) => const Text('BANDEJA')),
    ]);
    container = ProviderContainer(overrides: [
      appRouterProvider.overrideWithValue(router),
      marketplaceRepositoryProvider.overrideWithValue(mercado),
      artworkRepositoryProvider.overrideWithValue(catalogo),
      connectivityProvider.overrideWith((ref) => red.stream),
      authRepositoryProvider.overrideWithValue(auth),
      mensajeriaProvider.overrideWithValue(mensajeria),
      notificationsServiceProvider.overrideWithValue(avisos),
      pilotServiceProvider.overrideWithValue(piloto),
    ]);
    addTearDown(container.dispose);
    await tester.pumpWidget(UncontrolledProviderScope(
      container: container,
      // Con llave nueva la app se construye en la prueba (una `const` se arma al compilar) y su estado empieza limpio
      child: NarinoCulturaApp(key: UniqueKey()),
    ));
    await tester.pump();
  }

  MaterialApp app(WidgetTester tester) =>
      tester.widget<MaterialApp>(find.byType(MaterialApp));

  testWidgets('arma el router, el título y los dos temas de la marca',
      (tester) async {
    await montar(tester);

    expect(find.text('PANTALLA DE PRUEBA'), findsOneWidget);
    final materialApp = app(tester);
    expect(materialApp.title, AppConstants.appName);
    expect(materialApp.debugShowCheckedModeBanner, isFalse);
    expect(materialApp.theme!.brightness, Brightness.light);
    expect(materialApp.darkTheme!.brightness, Brightness.dark);
    expect(materialApp.theme!.colorScheme, AppTheme.light.colorScheme);
  });

  testWidgets('sigue el modo de tema elegido', (tester) async {
    await montar(tester);
    expect(app(tester).themeMode, ThemeMode.system);

    await container.read(themeModeProvider.notifier).setMode(ThemeMode.light);
    await tester.pump();

    expect(app(tester).themeMode, ThemeMode.light);
    expect(almacen['app_theme_mode'], 'light');
  });

  testWidgets('avisa una sola vez cuando un corazón falla', (tester) async {
    when(() => mercado.addFavorite('o1')).thenThrow(Exception('sin red'));
    await montar(tester);

    await container.read(favoritesProvider.notifier).toggleFavorite('o1');
    await tester.pump();
    await tester.pump();

    expect(find.textContaining('No se pudo agregar a favoritos'),
        findsOneWidget);
    // El aviso ya se mostró: el error se limpia para no repetirlo.
    expect(container.read(favoritesProvider).actionError, isNull);
  });

  testWidgets('al volver la red recarga lo que falló y lo dice',
      (tester) async {
    await montar(tester);
    final sub = container.listen(artworkProvider, (_, __) {});
    addTearDown(sub.close);
    await container.read(artworkProvider.notifier).loadCatalog();
    expect(container.read(artworkProvider).hasError, isTrue);

    red.add(false);
    await tester.pump();
    catalogo.online = true;
    red.add(true);
    await tester.pump();
    await tester.pump();

    expect(find.text('Conexión recuperada. Actualizando…'), findsOneWidget);
    expect(container.read(artworkProvider).hasError, isFalse);
    expect(container.read(artworkProvider).artworks, hasLength(1));
  });

  testWidgets('al volver la red no avisa si no había nada que recargar',
      (tester) async {
    await montar(tester);

    red.add(false);
    await tester.pump();
    red.add(true);
    await tester.pump();
    await tester.pump();

    expect(find.text('Conexión recuperada. Actualizando…'), findsNothing);
  });

  testWidgets('si la sesión expira se borran los datos de la persona',
      (tester) async {
    await montar(tester);
    final sub = container.listen(favoritesProvider, (_, __) {});
    addTearDown(sub.close);
    final antes = container.read(favoritesProvider.notifier);

    SessionExpiry.expire();
    SessionExpiry.consumeMessage();

    expect(container.read(favoritesProvider.notifier), isNot(same(antes)));
  });

  testWidgets('V-0035: cuando el router saca a alguien de una ruta que su rol no tiene, se lo dice',
      (tester) async {
    await montar(tester);
    avisoSinPermiso.value++;
    await tester.pump();
    expect(find.text('Esa página no está disponible para tu cuenta.'), findsOneWidget);

    // Al cerrar la app deja de escuchar: otro aviso ya no se muestra
    await tester.pumpWidget(const SizedBox());
    avisoSinPermiso.value++;
    await tester.pump();
    expect(find.text('Esa página no está disponible para tu cuenta.'), findsNothing);
  });

  testWidgets('al cerrar la app deja de escuchar la expiración',
      (tester) async {
    await montar(tester);
    final sub = container.listen(favoritesProvider, (_, __) {});
    addTearDown(sub.close);
    final antes = container.read(favoritesProvider.notifier);

    await tester.pumpWidget(const SizedBox());
    SessionExpiry.expire();
    SessionExpiry.consumeMessage();

    expect(container.read(favoritesProvider.notifier), same(antes));
  });

  // Visto en el celular: tras cerrar sesión y entrar con un comprador, la app lo trataba como artista (le pedía
  // disciplina) porque el rol se había calculado sin sesión y nadie lo volvía a calcular.
  testWidgets('al iniciar sesión se descarta lo que se calculó sin sesión', (tester) async {
    await montar(tester);
    final sub = container.listen(currentUserRoleProvider, (_, __) {});
    addTearDown(sub.close);
    expect(await container.read(currentUserRoleProvider.future), isNull);

    when(() => auth.login(email: any(named: 'email'), password: any(named: 'password'))).thenAnswer((_) async {
      almacen['jwt_access_token'] = _jwt('comprador', '7');
      return const UserModel(id: '7', email: 'c@x.co', nombre: 'Carlos', rol: 'comprador', isVerified: true);
    });
    await container.read(authProvider.notifier).login(email: 'c@x.co', password: 'clave');
    await tester.pump();

    expect(await container.read(currentUserRoleProvider.future), 'comprador');
  });

  testWidgets('un error al iniciar sesión no descarta nada', (tester) async {
    await montar(tester);
    final sub = container.listen(favoritesProvider, (_, __) {});
    addTearDown(sub.close);
    final antes = container.read(favoritesProvider.notifier);
    when(() => auth.login(email: any(named: 'email'), password: any(named: 'password')))
        .thenThrow(const FormatException('Correo o contraseña incorrectos.'));

    await container.read(authProvider.notifier).login(email: 'c@x.co', password: 'mala');
    await tester.pump();

    expect(container.read(favoritesProvider.notifier), same(antes));
  });

  group('notificaciones push', () {
    const evento = AvisoPush(
      titulo: 'Nuevo evento',
      texto: 'Noche andina',
      datos: {'event_id': 'e1', 'notification_id': 'n1', 'type': 'EVENT_PUBLISHED'},
    );

    testWidgets('tocar un aviso abre su destino, lo marca leído y recarga la bandeja', (tester) async {
      await montar(tester);

      mensajeria.tocados.add(evento);
      await tester.pumpAndSettle();

      expect(find.text('EVENTO e1'), findsOneWidget);
      verify(() => avisos.markRead('n1')).called(1);
      verify(() => avisos.list()).called(1);
    });

    testWidgets('un aviso sin destino ni id abre la bandeja y no marca nada', (tester) async {
      await montar(tester);

      mensajeria.tocados.add(const AvisoPush(titulo: 'Aviso'));
      await tester.pumpAndSettle();

      expect(find.text('BANDEJA'), findsOneWidget);
      verifyNever(() => avisos.markRead(any()));
    });

    testWidgets('si no se puede marcar leído igual abre el destino', (tester) async {
      when(() => avisos.markRead(any())).thenThrow(Exception('sin red'));
      await montar(tester);

      mensajeria.tocados.add(evento);
      await tester.pumpAndSettle();

      expect(find.text('EVENTO e1'), findsOneWidget);
      verify(() => avisos.list()).called(1);
    });

    testWidgets('el aviso que abrió la app cerrada lleva a su destino', (tester) async {
      await montar(tester, inicial: evento);
      await tester.pumpAndSettle();

      expect(find.text('EVENTO e1'), findsOneWidget);
    });

    testWidgets('con la app abierta lo muestra abajo, recarga la bandeja y «Ver» lo abre', (tester) async {
      await montar(tester);

      mensajeria.enPantalla.add(evento);
      await tester.pumpAndSettle();

      expect(find.text('Nuevo evento\nNoche andina'), findsOneWidget);
      verify(() => avisos.list()).called(1);

      await tester.tap(find.text('Ver'));
      await tester.pumpAndSettle();
      expect(find.text('EVENTO e1'), findsOneWidget);
    });

    testWidgets('un aviso con la app abierta sin título ni texto se anuncia igual', (tester) async {
      await montar(tester);

      mensajeria.enPantalla.add(const AvisoPush(titulo: 'Solo título'));
      await tester.pumpAndSettle();
      expect(find.text('Solo título'), findsOneWidget);

      mensajeria.enPantalla.add(const AvisoPush(texto: ''));
      await tester.pumpAndSettle();
      expect(find.text('Tienes un aviso nuevo.'), findsOneWidget);
    });

    testWidgets('al entrar registra el celular, y si la sesión se cae lo quita', (tester) async {
      await montar(tester);
      when(() => auth.login(email: any(named: 'email'), password: any(named: 'password'))).thenAnswer((_) async {
        almacen['jwt_access_token'] = _jwt('comprador', '7');
        return const UserModel(id: '7', email: 'c@x.co', nombre: 'Carlos', rol: 'comprador', isVerified: true);
      });

      await container.read(authProvider.notifier).login(email: 'c@x.co', password: 'clave');
      await tester.pumpAndSettle();
      mensajeria.fids.add('fid-1');
      await tester.pumpAndSettle();

      expect(mensajeria.registrados, 1);
      verify(() => avisos.registrarCelular('fid-1')).called(1);

      container.read(authProvider.notifier).forceSignOut();
      await tester.pumpAndSettle();

      verify(() => avisos.quitarCelular('fid-1')).called(1);
      expect(mensajeria.desregistrados, 1);
    });
  });

  group('prueba piloto guiada', () {
    testWidgets('fuera de una prueba no hay franja', (tester) async {
      await montar(tester);
      await tester.pumpAndSettle();
      expect(find.text('PANTALLA DE PRUEBA'), findsOneWidget);
      expect(find.textContaining('Prueba piloto'), findsNothing);
    });

    testWidgets('la franja va sobre todas las pantallas y al entrar la prueba queda a nombre de la cuenta',
        (tester) async {
      almacen['piloto_codigo'] = 'ABC234';
      await montar(tester);
      await tester.pumpAndSettle();
      expect(find.text('Prueba piloto · Tarea 1 de 2'), findsOneWidget);
      expect(find.text('PANTALLA DE PRUEBA'), findsOneWidget);
      expect(piloto.llamadas, ['ver ABC234']);

      when(() => auth.login(email: any(named: 'email'), password: any(named: 'password'))).thenAnswer((_) async {
        almacen['jwt_access_token'] = _jwt('comprador', '7');
        return const UserModel(id: '7', email: 'c@x.co', nombre: 'Carlos', rol: 'comprador', isVerified: true);
      });
      await container.read(authProvider.notifier).login(email: 'c@x.co', password: 'clave');
      await tester.pumpAndSettle();
      expect(piloto.llamadas, ['ver ABC234', 'link ABC234']);
    });
  });
}
