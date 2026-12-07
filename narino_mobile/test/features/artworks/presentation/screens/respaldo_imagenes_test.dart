import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:narino_cultura/shared/widgets/design/nc_foto_completa.dart';
import 'package:narino_cultura/core/theme/app_theme.dart';
import 'package:narino_cultura/features/artworks/presentation/screens/artwork_detail_screen/gallery_header.dart';
import 'package:narino_cultura/features/artworks/presentation/screens/artwork_detail_screen/image_empty.dart';
import 'package:narino_cultura/features/artworks/presentation/screens/artwork_detail_screen/image_error.dart';
import 'package:narino_cultura/features/artworks/presentation/screens/artwork_detail_screen/image_placeholder.dart';
import 'package:narino_cultura/features/artworks/presentation/screens/catalog_screen/artwork_card.dart';
import 'package:narino_cultura/features/artworks/presentation/screens/catalog_screen/catalog_skeleton_card.dart';
import 'package:narino_cultura/features/artworks/presentation/screens/my_artworks_screen/mis_obras_filtros.dart';
import 'package:narino_cultura/features/artworks/presentation/screens/my_artworks_screen/my_artwork_card.dart';
import 'package:narino_cultura/features/home/presentation/screens/home_screen.dart';
import 'package:narino_cultura/features/home/presentation/screens/home_screen/featured_artwork_tile.dart';
import 'package:narino_cultura/features/home/presentation/screens/home_screen/featured_strip.dart';
import 'package:narino_cultura/features/home/presentation/screens/home_screen/hero_image.dart';

import '../../../../support/covb_api.dart';
import '../../../../support/covb_app.dart';
import '../../../../support/filtros_obras.dart';
import '../../../../support/imagen_respaldo.dart';
import '../../../../support/pantalla_movil.dart';
import '../../../../support/test_helpers.dart';

const _url = 'http://x/obra.png';

void main() {
  setUp(() => covbInstalarApi((_) => (status: 200, data: <String, dynamic>{})));

  Future<void> montar(WidgetTester tester, Widget w,
          {List<Override> overrides = const []}) =>
      tester.pumpWidget(covbApp(
        Scaffold(body: SizedBox(width: 240, height: 300, child: w)),
        theme: AppTheme.light,
        overrides: overrides,
      ));

  group('foto que ya cargó: completa, sin recortar', () {
    for (final (nombre, tarjeta) in [
      ('del catálogo', CatalogArtworkCard(artwork: testArtwork(imagenes: const [_url]))),
      (
        'de Mis obras',
        MyArtworkCard(
            artwork: testArtwork(imagenes: const [_url]), onEdit: () {}, onAuction: () {}, onDelete: () {})
      ),
      ('destacada de Inicio', FeaturedArtworkTile(artwork: testArtwork(imagenes: const [_url]))),
    ]) {
      testWidgets('tarjeta $nombre', (tester) async {
        await montar(tester, tarjeta);
        final r = RespaldosDeImagen(tester);
        await r.mostrar(r.cargada);
        RespaldosDeImagen.esperarFotoCompleta(tester);
      });
    }
  });

  group('imagen de la obra que no carga', () {
    testWidgets(
        'tarjeta del catálogo: mientras carga y si falla muestra la paleta',
        (tester) async {
      await montar(tester,
          CatalogArtworkCard(artwork: testArtwork(imagenes: const [_url])));
      final r = RespaldosDeImagen(tester);
      final cargando = r.placeholder;
      final fallida = r.error;

      await r.mostrar(cargando);
      expect(find.byIcon(Icons.palette_outlined), findsOneWidget);
      await r.mostrar(fallida);
      expect(find.byIcon(Icons.palette_outlined), findsOneWidget);
    });

    testWidgets(
        'tarjeta de Mis obras: mientras carga y si falla muestra la paleta',
        (tester) async {
      await montar(
          tester,
          MyArtworkCard(
            artwork: testArtwork(imagenes: const [_url]),
            onEdit: () {},
            onAuction: () {},
            onDelete: () {},
          ));
      final r = RespaldosDeImagen(tester);
      final cargando = r.placeholder;
      final fallida = r.error;

      await r.mostrar(cargando);
      expect(find.byIcon(Icons.palette_outlined), findsOneWidget);
      await r.mostrar(fallida);
      expect(find.byIcon(Icons.palette_outlined), findsOneWidget);
    });

    testWidgets('obra destacada de Inicio: muestra el ícono de imagen',
        (tester) async {
      await montar(tester,
          FeaturedArtworkTile(artwork: testArtwork(imagenes: const [_url])));
      final r = RespaldosDeImagen(tester);
      final cargando = r.placeholder;
      final fallida = r.error;

      await r.mostrar(cargando);
      expect(find.byIcon(Icons.image_outlined), findsOneWidget);
      await r.mostrar(fallida);
      expect(find.byIcon(Icons.image_outlined), findsOneWidget);
    });

    testWidgets('portada de Inicio: el respaldo es el rótulo del Carnaval',
        (tester) async {
      await montar(
        tester,
        const HeroImage(),
        overrides: [
          homeFeaturedArtworksProvider(kHomeFeaturedLimit)
              .overrideWith((_) async => [
                    testArtwork(id: 'x1', imagenes: const [_url])
                  ]),
        ],
      );
      await tester.pump();
      await tester.pump();
      final r = RespaldosDeImagen(tester);
      final cargando = r.placeholder;
      final fallida = r.error;

      await r.mostrar(cargando);
      expect(find.text('[ CARNAVAL DE NEGROS Y BLANCOS ]'), findsOneWidget);
      await r.mostrar(fallida);
      expect(find.text('[ CARNAVAL DE NEGROS Y BLANCOS ]'), findsOneWidget);
    });

    testWidgets('galería del detalle: cargando, con error y sin imágenes',
        (tester) async {
      await montar(
          tester,
          GalleryHeader(
            artwork: testArtwork(imagenes: const [_url]),
            imagenActiva: 0,
            onTap: () {},
            onDotTap: (_) {},
          ));
      final r = RespaldosDeImagen(tester);
      expect(r.placeholder, isA<ImagePlaceholder>());
      expect(r.error, isA<ImageError>());
      // 7-dic: la obra se ve completa, sin recortar, sobre la misma foto desenfocada
      final cargada = r.cargada;
      expect(cargada, isA<NcFotoCompleta>());
      await r.mostrar(cargada);
      RespaldosDeImagen.esperarFotoCompletaDesenfocada(tester);

      await montar(
          tester,
          GalleryHeader(
            artwork: testArtwork(),
            imagenActiva: 0,
            onTap: () {},
            onDotTap: (_) {},
          ));
      expect(find.byType(ImageEmpty), findsOneWidget);
    });
  });

  group('Mis obras: filtros por estado', () {
    testWidgets('muestra los contadores y avisa el estado elegido',
        (tester) async {
      pantallaPequena(tester);
      final elegidos = <String?>[];
      await tester.pumpWidget(covbApp(
        Scaffold(
          body: MisObrasFiltros(
            obras: [
              testArtwork(id: '1'),
              testArtwork(id: '2', estado: 'en_subasta'),
              testArtwork(id: '3', estado: 'en_subasta'),
            ],
            filtro: null,
            onFiltro: elegidos.add,
          ),
        ),
        theme: AppTheme.light,
      ));

      await tester.tap(await mostrarFiltro(tester, 'En subasta'));
      await tester.pump();
      await tester.tap(await mostrarFiltro(tester, 'Todas'));
      await tester.pump();

      expect(elegidos, ['en_subasta', null]);
      expect(find.text('2'), findsOneWidget);
    });

    testWidgets('también se elige con el lector de pantalla', (tester) async {
      pantallaPequena(tester);
      final semantica = tester.ensureSemantics();
      final elegidos = <String?>[];
      await tester.pumpWidget(covbApp(
        Scaffold(
          body: MisObrasFiltros(
            obras: [testArtwork(id: '1', estado: 'vendida')],
            filtro: 'vendida',
            onFiltro: elegidos.add,
          ),
        ),
        theme: AppTheme.light,
      ));

      await mostrarFiltro(tester, 'Vendidas');
      tester.semantics.tap(find.semantics.byLabel('Vendidas: 1'));
      await tester.pump();

      expect(elegidos, ['vendida']);
      semantica.dispose();
    });
  });

  Iterable<Color?> bloques(WidgetTester tester) => tester
      .widgetList<Container>(find.descendant(
          of: find.byType(CatalogSkeletonCard),
          matching: find.byType(Container)))
      .map((c) => c.decoration)
      .whereType<BoxDecoration>()
      .map((d) => d.color);

  testWidgets('el esqueleto del catálogo usa bloques grises en modo claro',
      (tester) async {
    await tester.pumpWidget(covbApp(
      Scaffold(
          body: SizedBox(
              width: 200,
              height: 300,
              child: CatalogSkeletonCard(key: UniqueKey()))),
      theme: AppTheme.light,
    ));
    expect(bloques(tester), contains(Colors.black.withValues(alpha: 0.05)));
  });

  testWidgets('el esqueleto del catálogo usa bloques blancos en modo oscuro',
      (tester) async {
    await tester.pumpWidget(covbApp(
      const Scaffold(
          body:
              SizedBox(width: 200, height: 300, child: CatalogSkeletonCard())),
      theme: AppTheme.dark,
    ));
    expect(bloques(tester), contains(Colors.white.withValues(alpha: 0.06)));
  });
}
