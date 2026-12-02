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

import 'support/profile_fake_secure_storage.dart';
import 'support/test_helpers.dart';

class _MockMarketplaceRepo extends Mock implements MarketplaceRepository {}

class _MockAuthRepo extends Mock implements AuthRepository {}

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
  late ProviderContainer container;
  late _MockAuthRepo auth;

  setUp(() {
    almacen = installProfileFakeSecureStorage();
    mercado = _MockMarketplaceRepo();
    catalogo = _CatalogoRepo();
    auth = _MockAuthRepo();
    red = StreamController<bool>();
    when(() => mercado.getFavorites()).thenAnswer((_) async => []);
  });

  tearDown(() {
    red.close(); // no se espera: el future termina cuando se cierra el último oyente
  });

  Future<void> montar(WidgetTester tester) async {
    final router = GoRouter(routes: [
      GoRoute(
        path: '/',
        builder: (_, __) => const Scaffold(body: Text('PANTALLA DE PRUEBA')),
      ),
    ]);
    container = ProviderContainer(overrides: [
      appRouterProvider.overrideWithValue(router),
      marketplaceRepositoryProvider.overrideWithValue(mercado),
      artworkRepositoryProvider.overrideWithValue(catalogo),
      connectivityProvider.overrideWith((ref) => red.stream),
      authRepositoryProvider.overrideWithValue(auth),
    ]);
    addTearDown(container.dispose);
    await tester.pumpWidget(UncontrolledProviderScope(
      container: container,
      child: const NarinoCulturaApp(),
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
}
