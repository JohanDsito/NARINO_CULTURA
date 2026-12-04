import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:narino_cultura/core/providers/user_role_provider.dart';
import 'package:narino_cultura/features/artworks/domain/artwork_state.dart';
import 'package:narino_cultura/features/artworks/presentation/providers/artwork_provider.dart';
import 'package:narino_cultura/features/artworks/presentation/screens/catalog_screen.dart';
import 'package:narino_cultura/features/marketplace/presentation/providers/favorites_provider.dart';

import '../../../../support/covb_app.dart';
import '../../../../support/covb_artwork_notifier.dart';
import '../../../../support/covb_favorites_notifier.dart';
import '../../../../support/test_helpers.dart';

void main() {
  late CovbArtworkNotifier notifier;
  late CovbFavoritesNotifier favs;

  Future<void> abrir(
    WidgetTester tester, {
    ArtworkState state = const ArtworkState(),
    String? rol,
    bool animado = false,
  }) async {
    await tester.pumpWidget(const SizedBox()); // descarta el árbol anterior
    notifier = CovbArtworkNotifier(state);
    favs = CovbFavoritesNotifier();
    await tester.pumpWidget(covbApp(
      const CatalogScreen(),
      overrides: [
        artworkProvider.overrideWith((_) => notifier),
        favoritesProvider.overrideWith((_) => favs),
        categoriesProvider.overrideWith((ref) async => const []),
        currentUserRoleProvider.overrideWith((ref) async => rol),
      ],
    ));
    // Los esqueletos de carga animan sin parar: no se puede esperar a que cese.
    animado
        ? await tester.pump(const Duration(milliseconds: 100))
        : await tester.pumpAndSettle();
  }

  testWidgets('al abrir carga el catálogo y los favoritos pendientes',
      (tester) async {
    await abrir(tester);
    expect(notifier.llamadas, ['loadCatalog']);
    expect(favs.cargas, 1);
  });

  testWidgets('cuenta las obras: singular, plural y "buscando"',
      (tester) async {
    await abrir(tester, state: const ArtworkState(totalResultados: 1));
    expect(find.text('1 obra'), findsOneWidget);
    await abrir(tester,
        state: const ArtworkState(
            status: ArtworkStatus.loading, totalResultados: 9),
        animado: true);
    expect(find.text('Buscando obras…'), findsOneWidget);
  });

  testWidgets('el campo de búsqueda recuerda la búsqueda vigente',
      (tester) async {
    await abrir(tester, state: const ArtworkState(busqueda: 'tamo'));
    expect(find.widgetWithText(TextField, 'tamo'), findsOneWidget);
  });

  testWidgets('escribir busca tras la pausa (debounce) y recorta espacios',
      (tester) async {
    await abrir(tester);
    await tester.enterText(find.byType(TextField), '  barniz  ');
    await tester.pump(const Duration(milliseconds: 200));
    expect(notifier.llamadas.where((c) => c.startsWith('setBusqueda')), isEmpty,
        reason: 'aún dentro de la pausa');
    await tester.pump(const Duration(milliseconds: 300));
    expect(notifier.llamadas.last, 'setBusqueda:barniz');
  });

  testWidgets('escribir de nuevo reinicia la pausa', (tester) async {
    await abrir(tester);
    await tester.enterText(find.byType(TextField), 'b');
    await tester.pump(const Duration(milliseconds: 300));
    await tester.enterText(find.byType(TextField), 'ba');
    await tester.pump(const Duration(milliseconds: 300));
    expect(
        notifier.llamadas.where((c) => c.startsWith('setBusqueda')), isEmpty);
    await tester.pump(const Duration(milliseconds: 200));
    expect(notifier.llamadas.last, 'setBusqueda:ba');
  });

  testWidgets('borrar la búsqueda vacía el campo y busca de inmediato',
      (tester) async {
    await abrir(tester);
    await tester.enterText(find.byType(TextField), 'tamo');
    await tester.pump();
    await tester.tap(find.byTooltip('Borrar búsqueda'));
    await tester.pump();
    expect(notifier.llamadas.last, 'setBusqueda:');
    expect(find.widgetWithText(TextField, 'tamo'), findsNothing);
    expect(find.byTooltip('Borrar búsqueda'), findsNothing);
  });

  testWidgets('el botón Publicar solo lo ven artistas y administradores',
      (tester) async {
    await abrir(tester, rol: 'comprador');
    expect(find.byTooltip('Publicar obra'), findsNothing);

    await abrir(tester, rol: 'artista');
    expect(find.byTooltip('Publicar obra'), findsOneWidget);
    await tester.tap(find.byTooltip('Publicar obra'));
    await tester.pumpAndSettle();
    expect(find.text('ruta: /artworks/publish'), findsOneWidget);
  });

  testWidgets('el botón Artistas lleva al directorio de artistas', (tester) async {
    await abrir(tester, rol: 'comprador');
    await tester.tap(find.byTooltip('Artistas'));
    await tester.pumpAndSettle();
    expect(find.text('ruta: /artists'), findsOneWidget);
  });

  testWidgets('V-0035: el administrador modera, no vende: no ve «Publicar obra»',
      (tester) async {
    await abrir(tester, rol: 'admin');
    expect(find.byTooltip('Publicar obra'), findsNothing);
  });

  testWidgets('el chip Filtros abre el panel de filtros', (tester) async {
    await abrir(tester);
    await tester.tap(find.text('Filtros'));
    await tester.pumpAndSettle();
    expect(find.text('Ver resultados'), findsOneWidget);
    expect(find.text('Ordenar por'), findsOneWidget);
  });

  testWidgets('con obras: arrastrar hacia abajo recarga el catálogo',
      (tester) async {
    await abrir(
      tester,
      state: ArtworkState(
        status: ArtworkStatus.loaded,
        artworks: [testArtwork(id: '1', titulo: 'Uno')],
        totalResultados: 1,
        cargadas: 1,
      ),
    );
    notifier.llamadas.clear();
    await tester.fling(
        find.byType(CustomScrollView), const Offset(0, 400), 1000);
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    await tester.pump(const Duration(seconds: 1));
    expect(notifier.llamadas, contains('loadCatalog'));
  });
}
