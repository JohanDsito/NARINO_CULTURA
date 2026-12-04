import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:narino_cultura/core/providers/user_role_provider.dart';
import 'package:narino_cultura/features/artworks/domain/artwork_model.dart';
import 'package:narino_cultura/features/artworks/domain/artwork_state.dart';
import 'package:narino_cultura/features/artworks/presentation/providers/artwork_provider.dart';
import 'package:narino_cultura/features/artworks/presentation/screens/catalog_screen/artwork_card.dart';
import 'package:narino_cultura/features/artworks/presentation/screens/catalog_screen/artwork_favorite_button.dart';
import 'package:narino_cultura/features/artworks/presentation/screens/catalog_screen/catalog_body.dart';
import 'package:narino_cultura/features/artworks/presentation/screens/catalog_screen/catalog_load_more_footer.dart';
import 'package:narino_cultura/features/artworks/presentation/screens/catalog_screen/catalog_search_field.dart';
import 'package:narino_cultura/features/artworks/presentation/screens/catalog_screen/catalog_skeleton_card.dart';
import 'package:narino_cultura/features/artworks/presentation/screens/catalog_screen/category_chip.dart';
import 'package:narino_cultura/features/artworks/presentation/screens/catalog_screen/category_chips.dart';
import 'package:narino_cultura/features/marketplace/domain/favorite_model.dart';
import 'package:narino_cultura/features/marketplace/domain/marketplace_state.dart';
import 'package:narino_cultura/features/marketplace/presentation/providers/favorites_provider.dart';
import 'package:narino_cultura/core/theme/nc_theme.dart';
import 'package:narino_cultura/core/utils/money.dart';
import 'package:narino_cultura/shared/widgets/design/design.dart';

import '../../../../support/covb_app.dart';
import '../../../../support/covb_artwork_notifier.dart';
import '../../../../support/covb_favorites_notifier.dart';
import '../../../../support/test_helpers.dart';

void main() {
  late CovbArtworkNotifier notifier;

  Override artworks(ArtworkState s) {
    notifier = CovbArtworkNotifier(s);
    return artworkProvider.overrideWith((_) => notifier);
  }

  Widget sliverApp(Widget Function(ArtworkState) sliver, ArtworkState s,
      {List<Override> extra = const []}) {
    return covbApp(
      Scaffold(
        body: Consumer(
          builder: (context, ref, _) => CustomScrollView(
            slivers: [sliver(ref.watch(artworkProvider))],
          ),
        ),
      ),
      overrides: [artworks(s), ...extra],
    );
  }

  group('formatCOP en el catálogo (antes formatPrecioCOP)', () {
    test('separa los miles con punto', () {
      expect(formatCOP(410000), r'$410.000');
      expect(formatCOP(0), r'$0');
      expect(formatCOP(950), r'$950');
      expect(formatCOP(1500), r'$1.500');
      expect(formatCOP(1234567), r'$1.234.567');
    });
  });

  group('CatalogBody', () {
    testWidgets('cargando sin obras muestra 6 esqueletos', (tester) async {
      await tester.pumpWidget(sliverApp(
        (s) => CatalogBody(state: s),
        const ArtworkState(status: ArtworkStatus.loading),
      ));
      await tester.pump();
      expect(find.byType(CatalogSkeletonCard), findsWidgets);
    });

    testWidgets('con error muestra el mensaje y Reintentar recarga',
        (tester) async {
      await tester.pumpWidget(sliverApp(
        (s) => CatalogBody(state: s),
        const ArtworkState(
            status: ArtworkStatus.error, errorMessage: 'Sin conexión'),
      ));
      expect(find.text('No pudimos cargar el catálogo'), findsOneWidget);
      expect(find.text('Sin conexión'), findsOneWidget);
      await tester.tap(find.text('Reintentar'));
      await tester.pump();
      expect(notifier.llamadas, ['loadCatalog']);
    });

    testWidgets('vacío sin filtros: mensaje sin acción', (tester) async {
      await tester.pumpWidget(sliverApp(
        (s) => CatalogBody(state: s),
        const ArtworkState(status: ArtworkStatus.loaded),
      ));
      expect(find.text('Aún no hay obras'), findsOneWidget);
      expect(find.text('Limpiar filtros'), findsNothing);
    });

    testWidgets('vacío con filtros: ofrece Limpiar filtros', (tester) async {
      await tester.pumpWidget(sliverApp(
        (s) => CatalogBody(state: s),
        const ArtworkState(status: ArtworkStatus.loaded, busqueda: 'zzz'),
      ));
      expect(find.text('Nada con esos filtros'), findsOneWidget);
      await tester.tap(find.text('Limpiar filtros'));
      await tester.pump();
      expect(notifier.llamadas, ['limpiarFiltros']);
    });

    testWidgets('con obras pinta una tarjeta por obra', (tester) async {
      await tester.pumpWidget(sliverApp(
        (s) => CatalogBody(state: s),
        ArtworkState(
          status: ArtworkStatus.loaded,
          artworks: [
            testArtwork(id: '1', titulo: 'Uno'),
            testArtwork(id: '2', titulo: 'Dos'),
          ],
        ),
        extra: [
          favoritesProvider.overrideWith((_) => CovbFavoritesNotifier()),
        ],
      ));
      expect(find.byType(CatalogArtworkCard), findsNWidgets(2));
      expect(find.text('Uno'), findsOneWidget);
    });
  });

  group('CatalogLoadMoreFooter', () {
    Future<void> pumpFooter(WidgetTester tester, ArtworkState s) =>
        tester.pumpWidget(sliverApp(
          (st) => SliverToBoxAdapter(child: CatalogLoadMoreFooter(state: st)),
          s,
        ));

    final obras = [testArtwork(id: '1')];

    testWidgets('sin cargar nada no pinta nada', (tester) async {
      await pumpFooter(tester, const ArtworkState());
      expect(find.byType(CircularProgressIndicator), findsNothing);
      expect(find.textContaining('Llegaste'), findsNothing);
    });

    testWidgets('mientras trae la siguiente página muestra el indicador',
        (tester) async {
      await pumpFooter(
          tester,
          ArtworkState(
              status: ArtworkStatus.loaded,
              artworks: obras,
              isLoadingMore: true));
      expect(find.byType(CircularProgressIndicator), findsOneWidget);
    });

    testWidgets('si falla la página muestra el motivo y reintenta',
        (tester) async {
      await pumpFooter(
          tester,
          ArtworkState(
              status: ArtworkStatus.loaded,
              artworks: obras,
              loadMoreError: 'Sin red'));
      expect(find.textContaining('No se pudieron cargar más obras. Sin red'),
          findsOneWidget);
      await tester.tap(find.text('Reintentar'));
      await tester.pump();
      expect(notifier.llamadas, ['loadMore']);
    });

    testWidgets('al agotar páginas avisa que llegó al final', (tester) async {
      await pumpFooter(
          tester,
          ArtworkState(
              status: ArtworkStatus.loaded,
              artworks: obras,
              page: 2,
              cargadas: 3,
              totalResultados: 3));
      expect(find.text('Llegaste al final · 3 obras'), findsOneWidget);
    });

    testWidgets('en la primera página (aún quedan) no pinta nada',
        (tester) async {
      await pumpFooter(
          tester,
          ArtworkState(
              status: ArtworkStatus.loaded,
              artworks: obras,
              cargadas: 1,
              totalResultados: 5));
      expect(find.byType(CircularProgressIndicator), findsNothing);
      expect(find.textContaining('Llegaste'), findsNothing);
    });
  });

  group('CatalogSearchField', () {
    testWidgets('escribir avisa y el botón de borrar aparece con texto',
        (tester) async {
      final ctrl = TextEditingController();
      final cambios = <String>[];
      var borrado = 0;
      await tester.pumpWidget(covbApp(Scaffold(
        body: StatefulBuilder(
          builder: (context, setState) => CatalogSearchField(
            controller: ctrl,
            onChanged: (v) {
              cambios.add(v);
              setState(() {});
            },
            onClear: () => borrado++,
          ),
        ),
      )));
      expect(find.byTooltip('Borrar búsqueda'), findsNothing);
      await tester.enterText(find.byType(TextField), 'tamo');
      await tester.pump();
      expect(cambios, ['tamo']);
      await tester.tap(find.byTooltip('Borrar búsqueda'));
      expect(borrado, 1);
    });
  });

  group('NcEmptyState en el catálogo (antes CatalogStateMessage)', () {
    testWidgets('con acción muestra el botón y lo dispara', (tester) async {
      var n = 0;
      await tester.pumpWidget(covbApp(Scaffold(
        body: Builder(
          builder: (context) => NcEmptyState(
            icon: Icons.info,
            accent: context.nc.catalogo,
            title: 'T',
            message: 'M',
            actionLabel: 'Hacer',
            onAction: () => n++,
          ),
        ),
      )));
      await tester.tap(find.text('Hacer'));
      expect(n, 1);
    });

    testWidgets('sin acción no muestra botón', (tester) async {
      await tester.pumpWidget(covbApp(Scaffold(
        body: Builder(
          builder: (context) => NcEmptyState(
            icon: Icons.info,
            accent: context.nc.catalogo,
            title: 'T',
            message: 'M',
          ),
        ),
      )));
      expect(find.text('T'), findsOneWidget);
      expect(find.byType(ElevatedButton), findsNothing);
    });
  });

  group('CategoryChip', () {
    testWidgets('muestra icono opcional y responde al toque', (tester) async {
      var n = 0;
      await tester.pumpWidget(covbApp(Scaffold(
        body: Builder(
          builder: (context) => CategoryChip(
            label: 'Pintura',
            selected: true,
            accent: context.nc.catalogo,
            icon: Icons.tune_rounded,
            onTap: () => n++,
          ),
        ),
      )));
      expect(find.byIcon(Icons.tune_rounded), findsOneWidget);
      await tester.tap(find.text('Pintura'));
      expect(n, 1);
    });
  });

  group('CategoryChips', () {
    final categorias = [
      const CategoryModel(id: 1, name: 'Pintura', slug: 'p'),
      const CategoryModel(id: 2, name: 'Fotografia', slug: 'f'),
    ];

    Widget app(ArtworkState s, {VoidCallback? onFilter}) => covbApp(
          Scaffold(
            body: Consumer(
              builder: (context, ref, _) => CategoryChips(
                state: ref.watch(artworkProvider),
                onFilterTap: onFilter ?? () {},
              ),
            ),
          ),
          overrides: [
            artworks(s),
            categoriesProvider.overrideWith((ref) async => categorias),
          ],
        );

    testWidgets('lista Filtros, Todas y las categorías con tilde',
        (tester) async {
      await tester.pumpWidget(app(const ArtworkState()));
      await tester.pumpAndSettle();
      expect(find.text('Filtros'), findsOneWidget);
      expect(find.text('Todas'), findsOneWidget);
      expect(find.text('Pintura'), findsOneWidget);
      expect(find.text('Fotografía'), findsOneWidget);
    });

    testWidgets('el contador de Filtros refleja los filtros activos',
        (tester) async {
      await tester.pumpWidget(app(
          const ArtworkState(categoriaFiltro: '1', ordenarPor: 'precio_asc')));
      await tester.pumpAndSettle();
      expect(find.text('Filtros · 2'), findsOneWidget);
    });

    testWidgets('tocar Filtros llama a onFilterTap', (tester) async {
      var n = 0;
      await tester.pumpWidget(app(const ArtworkState(), onFilter: () => n++));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Filtros'));
      expect(n, 1);
    });

    testWidgets('elegir una categoría la aplica y volver a tocarla la quita',
        (tester) async {
      await tester.pumpWidget(app(const ArtworkState()));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Pintura'));
      await tester.pump();
      expect(notifier.llamadas, ['setCategoria:1']);
      await tester.tap(find.text('Pintura'));
      await tester.pump();
      expect(notifier.llamadas.last, 'setCategoria:null');
      await tester.tap(find.text('Todas'));
      await tester.pump();
      expect(notifier.llamadas.last, 'setCategoria:null');
    });
  });

  group('CatalogArtworkCard', () {
    Widget app(ArtworkModel a, {FavoritesState? favs}) => covbApp(
          Scaffold(
              body: SizedBox(
                  width: 180,
                  height: 260,
                  child: CatalogArtworkCard(artwork: a))),
          overrides: [
            favoritesProvider.overrideWith((_) =>
                CovbFavoritesNotifier(inicial: favs ?? const FavoritesState())),
          ],
        );

    testWidgets('obra con precio: título, artista y precio formateado',
        (tester) async {
      await tester.pumpWidget(app(testArtwork(
          titulo: 'Máscara', artistaNombre: 'Ana', precio: 1250000)));
      expect(find.text('Máscara'), findsOneWidget);
      expect(find.text('Ana'), findsOneWidget);
      expect(find.text(r'$1.250.000'), findsOneWidget);
      expect(find.text('En subasta'), findsNothing);
    });

    testWidgets('sin precio dice En exhibición', (tester) async {
      await tester.pumpWidget(app(testArtwork()));
      expect(find.text('En exhibición'), findsOneWidget);
    });

    testWidgets('subastada y vendida llevan su insignia', (tester) async {
      await tester.pumpWidget(app(testArtwork(estado: 'en_subasta')));
      expect(find.text('En subasta'), findsOneWidget);
      await tester.pumpWidget(app(testArtwork(estado: 'vendida')));
      expect(find.text('Vendida'), findsOneWidget);
    });

    testWidgets('la etiqueta semántica incluye precio e insignia',
        (tester) async {
      await tester.pumpWidget(app(testArtwork(
          titulo: 'Máscara',
          artistaNombre: 'Ana',
          precio: 1500,
          estado: 'vendida')));
      expect(find.bySemanticsLabel('Máscara, de Ana, \$1.500, Vendida'),
          findsOneWidget);
    });

    testWidgets('tocar la tarjeta abre el detalle de la obra', (tester) async {
      await tester.pumpWidget(app(testArtwork(id: '77')));
      await tester.tap(find.text('Obra de prueba'));
      await tester.pumpAndSettle();
      expect(find.text('ruta: /artworks/77'), findsOneWidget);
    });
  });

  group('ArtworkFavoriteButton', () {
    Widget app(CovbFavoritesNotifier n, ArtworkModel a) => covbApp(
          Scaffold(body: ArtworkFavoriteButton(artwork: a)),
          overrides: [favoritesProvider.overrideWith((_) => n)],
        );

    testWidgets('V-0035: el administrador no ve el corazón', (tester) async {
      await tester.pumpWidget(covbApp(
        Scaffold(body: ArtworkFavoriteButton(artwork: testArtwork(id: '9'))),
        overrides: [
          favoritesProvider.overrideWith((_) => CovbFavoritesNotifier()),
          currentUserRoleProvider.overrideWith((ref) async => 'admin'),
        ],
      ));
      await tester.pump();
      expect(find.byIcon(Icons.favorite_border_rounded), findsNothing);
    });

    testWidgets('no favorita: corazón vacío y etiqueta Agregar',
        (tester) async {
      final n = CovbFavoritesNotifier();
      await tester.pumpWidget(app(n, testArtwork(id: '9')));
      expect(find.byIcon(Icons.favorite_border_rounded), findsOneWidget);
      expect(find.bySemanticsLabel('Agregar a favoritos'), findsOneWidget);
    });

    testWidgets('tocar alterna el favorito de esa obra', (tester) async {
      final n = CovbFavoritesNotifier();
      await tester.pumpWidget(app(n, testArtwork(id: '9')));
      await tester.tap(find.byIcon(Icons.favorite_border_rounded));
      await tester.pumpAndSettle();
      expect(n.alternados, ['9']);
      expect(find.byIcon(Icons.favorite_rounded), findsOneWidget);
      expect(find.bySemanticsLabel('Quitar de favoritos'), findsOneWidget);
    });

    testWidgets('ya favorita: corazón lleno desde el inicio', (tester) async {
      final n = CovbFavoritesNotifier(
        inicial: const FavoritesState(
          status: MarketplaceStatus.success,
          favorites: [
            FavoriteModel(
                id: 'f',
                obraId: '9',
                obraTitulo: 'x',
                artistaNombre: 'y',
                estado: 'disponible'),
          ],
        ),
      );
      await tester.pumpWidget(app(n, testArtwork(id: '9')));
      expect(find.byIcon(Icons.favorite_rounded), findsOneWidget);
    });
  });
}
