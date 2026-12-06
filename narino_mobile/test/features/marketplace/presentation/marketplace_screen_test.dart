// La pantalla se construye sin `const` a propósito: así la línea del
// constructor queda ejecutada (cobertura) y no solo evaluada en compilación.

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:mocktail/mocktail.dart';
import 'package:narino_cultura/core/providers/user_role_provider.dart';
import 'package:narino_cultura/features/artworks/data/artwork_repository.dart';
import 'package:narino_cultura/features/artworks/domain/artwork_model.dart';
import 'package:narino_cultura/features/artworks/presentation/providers/artwork_provider.dart';
import 'package:narino_cultura/features/marketplace/data/marketplace_repository.dart';
import 'package:narino_cultura/features/marketplace/presentation/providers/cart_provider.dart';
import 'package:narino_cultura/features/marketplace/presentation/screens/marketplace_screen.dart';

import '../support/mkt_factories.dart';
import '../support/mkt_pump_app.dart';
import '../../../support/pautas_accesibilidad.dart';
import 'package:narino_cultura/shared/widgets/design/design.dart';

class _MockRepo extends Mock implements MarketplaceRepository {}

class _MockArtworks extends Mock implements ArtworkRepository {}

void main() {
  late _MockRepo repo;
  late int cargasObras;

  setUp(() {
    repo = _MockRepo();
    cargasObras = 0;
    when(() => repo.getCart()).thenAnswer((_) async => [mktCartItem()]);
    when(() => repo.getFavorites()).thenAnswer((_) async => []);
  });

  Future<void> abrir(
    WidgetTester tester, {
    List<ArtworkModel>? obras,
    Object? falla,
    String? role,
    double height = 1600,
    bool oscuro = false,
  }) =>
      mktPumpApp(
        tester,
        // Sobre el fondo del shell, como la ve la persona (la pantalla es transparente)
        NcFondoCarnaval(child: MarketplaceScreen(key: UniqueKey())),
        height: height,
        dark: oscuro,
        overrides: [
          marketplaceRepositoryProvider.overrideWithValue(repo),
          currentUserRoleProvider.overrideWith((ref) async => role),
          tiendaObrasProvider.overrideWith((ref) async {
            cargasObras++;
            if (falla != null) throw falla;
            return obras ??
                [
                  mktArtwork(id: 'a1', titulo: 'Cóndor Andino'),
                  mktArtwork(id: 'a2', titulo: 'Luna de Pasto'),
                ];
          }),
        ],
      );

  testWidgets('al volver a la pestaña se ven las obras guardadas y se actualizan en segundo plano', (tester) async {
    await abrir(tester);
    expect(cargasObras, 1);
    final pantalla = tester.element(find.byType(MarketplaceScreen));
    // La lista queda guardada al salir (en la app la guarda `guardarPor`)
    ProviderScope.containerOf(pantalla).listen(tiendaObrasProvider, (_, __) {});
    final router = GoRouter.of(pantalla);

    router.go('/marketplace/cart');
    await mktSettle(tester);
    router.go('/aqui');
    await tester.pump();
    expect(find.text('Cóndor Andino'), findsOneWidget);
    await mktSettle(tester);
    expect(cargasObras, 2);
    expect(find.text('Cóndor Andino'), findsOneWidget);
  });

  testWidgets('muestra el banner, el conteo y las obras disponibles',
      (tester) async {
    await abrir(tester);

    // El título del encabezado; «Tienda» también es la pestaña interna (V-0033)
    expect(find.descendant(of: find.byType(NcGlassHeader), matching: find.text('Tienda')), findsOneWidget);
    expect(find.descendant(of: find.byType(TabBar), matching: find.text('Subastas')), findsOneWidget);
    expect(find.text('ARTESANOS & MARKETPLACE'), findsOneWidget);
    expect(find.text('Compra directo al creador'), findsOneWidget);
    expect(find.text('Disponibles ahora'), findsOneWidget);
    expect(find.text('2 obras'), findsOneWidget);
    expect(find.text('Cóndor Andino'), findsOneWidget);
    expect(find.text('Luna de Pasto'), findsOneWidget);
  });

  testWidgets('al abrir carga el carrito y los favoritos', (tester) async {
    await abrir(tester);
    verify(() => repo.getCart()).called(1);
    verify(() => repo.getFavorites()).called(1);
  });

  testWidgets('sin sesión no hay botón de carrito', (tester) async {
    await abrir(tester, role: null);
    expect(find.byTooltip('Carrito'), findsNothing);
    expect(find.byTooltip('Favoritos'), findsOneWidget);
  });

  testWidgets('con sesión el carrito muestra cuántas obras hay y navega',
      (tester) async {
    await abrir(tester, role: 'comprador');

    expect(find.byTooltip('Carrito'), findsOneWidget);
    expect(find.text('1'), findsOneWidget); // insignia del carrito

    await tester.tap(find.byTooltip('Carrito'));
    await mktSettle(tester);
    expect(find.text('ruta:/marketplace/cart'), findsOneWidget);
  });

  testWidgets('el corazón del encabezado abre Favoritos', (tester) async {
    await abrir(tester);
    await tester.tap(find.byTooltip('Favoritos'));
    await mktSettle(tester);
    expect(find.text('ruta:/marketplace/favorites'), findsOneWidget);
  });

  group('atajos del banner', () {
    testWidgets('comprador: compras y favoritos, sin "Mis ventas"',
        (tester) async {
      await abrir(tester, role: 'comprador');
      expect(find.text('Mis compras'), findsOneWidget);
      expect(find.text('Mis ventas'), findsNothing);

      await tester.tap(find.text('Mis compras'));
      await mktSettle(tester);
      expect(find.text('ruta:/marketplace/purchases'), findsOneWidget);
    });

    testWidgets('artista ve además "Mis ventas"', (tester) async {
      await abrir(tester, role: 'artista');

      await tester.tap(find.text('Mis ventas'));
      await mktSettle(tester);

      expect(find.text('ruta:/marketplace/sales'), findsOneWidget);
    });

    testWidgets('el atajo "Favoritos" del banner también navega',
        (tester) async {
      await abrir(tester);
      // El texto del atajo (el del encabezado es un tooltip, no un Text).
      await tester.tap(find.text('Favoritos'));
      await mktSettle(tester);
      expect(find.text('ruta:/marketplace/favorites'), findsOneWidget);
    });
  });

  testWidgets('sin obras: la tienda está por abrir y lleva al catálogo',
      (tester) async {
    await abrir(tester, obras: const []);

    expect(find.text('La tienda está por abrir'), findsOneWidget);
    expect(find.text('0 obras'), findsOneWidget);

    await tester.tap(find.text('Ver catálogo'));
    await mktSettle(tester);
    expect(find.text('ruta:/catalog'), findsOneWidget);
  });

  testWidgets('error: motivo y Reintentar vuelve a pedir las obras',
      (tester) async {
    await abrir(tester, falla: 'Sin conexión');

    expect(find.text('No pudimos cargar la tienda'), findsOneWidget);
    expect(find.text('Sin conexión'), findsOneWidget);
    expect(cargasObras, 1);

    await tester.tap(find.text('Reintentar'));
    await mktSettle(tester);

    expect(cargasObras, 2);
  });

  testWidgets('mientras cargan las obras muestra un indicador',
      (tester) async {
    await mktPumpApp(tester, const MarketplaceScreen(), overrides: [
      marketplaceRepositoryProvider.overrideWithValue(repo),
      currentUserRoleProvider.overrideWith((ref) async => null),
      tiendaObrasProvider.overrideWith((ref) async {
        await Future<void>.delayed(const Duration(seconds: 1));
        return <ArtworkModel>[];
      }),
    ]);

    expect(find.byType(CircularProgressIndicator), findsOneWidget);
    await tester.pump(const Duration(seconds: 2));
  });

  testWidgets('deslizar hacia abajo recarga obras y carrito', (tester) async {
    await abrir(tester, height: 500);
    expect(cargasObras, 1);

    await tester.fling(
        find.byType(CustomScrollView), const Offset(0, 400), 1000);
    await mktSettle(tester);
    await tester.pump(const Duration(seconds: 1));

    expect(cargasObras, 2);
    verify(() => repo.getCart()).called(2);
  });

  testWidgets('si falla la recarga de obras igual termina de refrescar',
      (tester) async {
    await abrir(tester, falla: 'Sin conexión', height: 500);

    await tester.fling(
        find.byType(CustomScrollView), const Offset(0, 400), 1000);
    await mktSettle(tester);
    await tester.pump(const Duration(seconds: 1));

    // El refresco no se queda colgado aunque la recarga falle.
    expect(cargasObras, 2);
    expect(find.byType(RefreshProgressIndicator), findsNothing);
  });

  testWidgets('las obras salen del repositorio de obras (solo disponibles)',
      (tester) async {
    final obras = _MockArtworks();
    when(obras.getDisponibles)
        .thenAnswer((_) async => [mktArtwork(titulo: 'Del repositorio')]);
    await mktPumpApp(tester, const MarketplaceScreen(), overrides: [
      marketplaceRepositoryProvider.overrideWithValue(repo),
      currentUserRoleProvider.overrideWith((ref) async => null),
      artworkRepositoryProvider.overrideWithValue(obras),
    ]);

    expect(find.text('Del repositorio'), findsOneWidget);
    verify(obras.getDisponibles).called(1);
  });

  // RNF09 (a)
  testWidgets('cumple las pautas de accesibilidad en claro y oscuro', (tester) async {
    await expectPautasAccesibilidad(
        tester, (tema) => abrir(tester, oscuro: tema.brightness == Brightness.dark));
  });
}
