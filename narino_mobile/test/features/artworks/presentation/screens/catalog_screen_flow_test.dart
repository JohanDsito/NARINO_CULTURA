import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:narino_cultura/core/providers/user_role_provider.dart';
import 'package:narino_cultura/features/artworks/domain/artwork_state.dart';
import 'package:narino_cultura/features/artworks/presentation/providers/artwork_provider.dart';
import 'package:narino_cultura/features/artworks/presentation/screens/catalog_screen.dart';
import 'package:narino_cultura/features/marketplace/presentation/providers/favorites_provider.dart';
import 'package:narino_cultura/features/musicians/presentation/providers/musician_provider.dart';

import '../../../../support/cobd_musicos.dart';
import '../../../../support/covb_app.dart';
import '../../../../support/covb_artwork_notifier.dart';
import '../../../../support/covb_favorites_notifier.dart';
import '../../../../support/test_helpers.dart';

void main() {
  late CovbArtworkNotifier notifier;
  late CovbFavoritesNotifier favs;
  late CobdRepoMusicos musicos;

  Future<void> abrir(
    WidgetTester tester, {
    ArtworkState state = const ArtworkState(),
    String? rol,
    bool animado = false,
    CobdRepoMusicos? repoMusicos,
  }) async {
    await tester.pumpWidget(const SizedBox()); // descarta el árbol anterior
    notifier = CovbArtworkNotifier(state);
    favs = CovbFavoritesNotifier();
    musicos = repoMusicos ?? CobdRepoMusicos();
    await tester.pumpWidget(covbApp(
      const CatalogScreen(),
      overrides: [
        artworkProvider.overrideWith((_) => notifier),
        favoritesProvider.overrideWith((_) => favs),
        categoriesProvider.overrideWith((ref) async => const []),
        currentUserRoleProvider.overrideWith((ref) async => rol),
        musicianRepositoryProvider.overrideWithValue(musicos),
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

  testWidgets('«Añadir obra» solo lo ve el artista y pregunta si es de arte o musical',
      (tester) async {
    await abrir(tester, rol: 'comprador');
    expect(find.byTooltip('Añadir obra'), findsNothing);

    await abrir(tester, rol: 'artista');
    expect(find.byTooltip('Añadir obra'), findsOneWidget);
    await tester.tap(find.byTooltip('Añadir obra'));
    await tester.pumpAndSettle();
    expect(find.text('¿Qué quieres añadir?'), findsOneWidget);
    expect(find.text('Obra musical'), findsOneWidget);
    await tester.tap(find.text('Obra de arte'));
    await tester.pumpAndSettle();
    expect(find.text('ruta: /artworks/publish'), findsOneWidget);
  });

  testWidgets('el botón Artistas lleva al directorio de artistas', (tester) async {
    await abrir(tester, rol: 'comprador');
    await tester.tap(find.byTooltip('Artistas'));
    await tester.pumpAndSettle();
    expect(find.text('ruta: /artists'), findsOneWidget);
  });

  testWidgets('V-0035: el administrador modera, no vende: no ve «Añadir obra»',
      (tester) async {
    await abrir(tester, rol: 'admin');
    expect(find.byTooltip('Añadir obra'), findsNothing);
  });

  group('pestaña de obras musicales', () {
    CobdRepoMusicos conObras() => CobdRepoMusicos()
      ..paginasCatalogo = [
        [
          cobdObraCatalogo(id: 'a', title: 'Bambuco nuevo', musico: 'Lucía'),
          cobdObraCatalogo(id: 'b', title: 'Sanjuanito', musico: 'Banda'),
        ],
        [cobdObraCatalogo(id: 'c', title: 'Pasillo viejo')],
      ]
      ..totalCatalogo = 3;

    testWidgets('abre en arte sin pedir música; al cambiar muestra las obras musicales',
        (tester) async {
      await abrir(tester, repoMusicos: conObras());
      expect(find.text('ARTES PLÁSTICAS'), findsOneWidget);
      expect(find.text('Filtros'), findsOneWidget);
      expect(musicos.consultasCatalogo, isEmpty);

      await tester.tap(find.text('Obras musicales'));
      await tester.pumpAndSettle();
      expect(find.text('MÚSICA'), findsOneWidget);
      expect(find.text('3 obras musicales, la más reciente primero'),
          findsOneWidget);
      expect(find.text('Bambuco nuevo'), findsOneWidget);
      expect(find.text('Lucía'), findsOneWidget);
      // Los filtros de categoría son del arte
      expect(find.text('Filtros'), findsNothing);
      expect(musicos.consultasCatalogo.single, {'search': null, 'page': 1});
    });

    testWidgets('una sola obra se cuenta en singular, y mientras carga lo dice',
        (tester) async {
      final repo = CobdRepoMusicos()
        ..paginasCatalogo = [
          [cobdObraCatalogo()]
        ];
      final puerta = Completer<void>();
      repo.puertaCatalogo = puerta.future;
      await abrir(tester, repoMusicos: repo);
      await tester.tap(find.text('Obras musicales'));
      await tester.pump();
      expect(find.text('Buscando obras musicales…'), findsOneWidget);
      puerta.complete();
      await tester.pumpAndSettle();
      expect(find.text('1 obra musical, la más reciente primero'),
          findsOneWidget);
    });

    testWidgets('buscar en música busca obras musicales, no obras de arte, y cada pestaña guarda su búsqueda',
        (tester) async {
      await abrir(tester,
          state: const ArtworkState(busqueda: 'tamo'), repoMusicos: conObras());
      await tester.tap(find.text('Obras musicales'));
      await tester.pumpAndSettle();
      expect(find.widgetWithText(TextField, 'tamo'), findsNothing,
          reason: 'la búsqueda del arte no pasa a la música');

      await tester.enterText(find.byType(TextField), '  galeras ');
      await tester.pump(const Duration(milliseconds: 500));
      await tester.pumpAndSettle();
      expect(musicos.consultasCatalogo.last, {'search': 'galeras', 'page': 1});
      expect(notifier.llamadas.where((c) => c.startsWith('setBusqueda')),
          isEmpty);

      await tester.tap(find.text('Obras de arte'));
      await tester.pumpAndSettle();
      expect(find.widgetWithText(TextField, 'tamo'), findsOneWidget);
      await tester.tap(find.text('Obras musicales'));
      await tester.pumpAndSettle();
      expect(find.widgetWithText(TextField, 'galeras'), findsOneWidget);
    });

    testWidgets('una búsqueda a medio escribir no se aplica a la otra pestaña',
        (tester) async {
      await abrir(tester, repoMusicos: conObras());
      await tester.enterText(find.byType(TextField), 'barniz');
      await tester.pump(const Duration(milliseconds: 100));
      await tester.tap(find.text('Obras musicales'));
      await tester.pump(const Duration(milliseconds: 600));
      await tester.pumpAndSettle();
      expect(notifier.llamadas.where((c) => c.startsWith('setBusqueda')),
          isEmpty);
      expect(musicos.consultasCatalogo.map((c) => c['search']), [null]);
    });

    testWidgets('borrar la búsqueda en música vuelve a la lista completa',
        (tester) async {
      await abrir(tester, repoMusicos: conObras());
      await tester.tap(find.text('Obras musicales'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField), 'x');
      await tester.pump(const Duration(milliseconds: 500));
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Borrar búsqueda'));
      await tester.pumpAndSettle();
      expect(musicos.consultasCatalogo.last, {'search': null, 'page': 1});
    });

    testWidgets('al bajar trae la página siguiente de música hasta el final',
        (tester) async {
      await abrir(tester, repoMusicos: conObras());
      await tester.tap(find.text('Obras musicales'));
      await tester.pumpAndSettle();
      await tester.drag(find.byType(CustomScrollView), const Offset(0, -400));
      await tester.pumpAndSettle();
      expect(musicos.consultasCatalogo.last, {'search': null, 'page': 2});
      await tester.drag(find.byType(CustomScrollView), const Offset(0, -2000));
      await tester.pumpAndSettle();
      expect(find.text('Pasillo viejo'), findsOneWidget);
      expect(find.text('Llegaste al final · 3 obras musicales'), findsOneWidget);
      expect(notifier.llamadas.where((c) => c == 'loadMore'), isEmpty);
    });

    testWidgets('deslizar para actualizar recarga la música, no el arte',
        (tester) async {
      // Una sola página: así el gesto no pide además la página siguiente
      await abrir(tester,
          repoMusicos: CobdRepoMusicos()
            ..paginasCatalogo = [
              [cobdObraCatalogo()]
            ]);
      await tester.tap(find.text('Obras musicales'));
      await tester.pumpAndSettle();
      final cargasArte = notifier.llamadas.where((c) => c == 'loadCatalog').length;
      await tester.fling(
          find.byType(CustomScrollView), const Offset(0, 600), 1000);
      await tester.pumpAndSettle();
      expect(musicos.consultasCatalogo, [
        {'search': null, 'page': 1},
        {'search': null, 'page': 1},
      ]);
      expect(notifier.llamadas.where((c) => c == 'loadCatalog').length,
          cargasArte);
    });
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
