import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:narino_cultura/features/artworks/domain/artwork_model.dart';
import 'package:narino_cultura/features/artworks/presentation/screens/artwork_detail_screen/artist_tile.dart';
import 'package:narino_cultura/features/artworks/presentation/screens/artwork_detail_screen/description_block.dart';
import 'package:narino_cultura/features/artworks/presentation/screens/artwork_detail_screen/detail_header.dart';
import 'package:narino_cultura/features/artworks/presentation/screens/artwork_detail_screen/error_view.dart';
import 'package:narino_cultura/features/artworks/presentation/screens/artwork_detail_screen/facts_grid.dart';
import 'package:narino_cultura/features/artworks/presentation/screens/artwork_detail_screen/gallery_header.dart';
import 'package:narino_cultura/features/artworks/presentation/screens/artwork_detail_screen/image_empty.dart';
import 'package:narino_cultura/features/artworks/presentation/screens/artwork_detail_screen/image_error.dart';
import 'package:narino_cultura/features/artworks/presentation/screens/artwork_detail_screen/image_placeholder.dart';
import 'package:narino_cultura/features/artworks/presentation/screens/artwork_detail_screen/loading_view.dart';
import 'package:narino_cultura/features/artworks/presentation/screens/artwork_detail_screen/page_dots.dart';
import 'package:narino_cultura/features/artworks/presentation/screens/artwork_detail_screen/share_option.dart';
import 'package:narino_cultura/features/artworks/presentation/screens/artwork_detail_screen/zoom_button.dart';
import 'package:narino_cultura/features/artworks/presentation/screens/artwork_detail_screen/zoom_gallery.dart';

import '../../../../support/covb_app.dart';

ArtworkModel _obra({
  String estado = 'disponible',
  double? precio,
  String categoria = 'Pintura',
  String? tecnica,
  String? dimensiones,
  int? anio,
  int vistas = 0,
  String artistaSlug = '',
  String artistaNombre = 'ana díaz',
  String? foto,
  List<String> imagenes = const [],
  String titulo = 'Máscara',
  bool esDePrueba = false,
}) =>
    ArtworkModel(
      id: '1',
      titulo: titulo,
      descripcion: '',
      categoria: categoria,
      tecnica: tecnica,
      dimensiones: dimensiones,
      anio: anio,
      precio: precio,
      estado: estado,
      imagenes: imagenes,
      artistaId: 'a',
      artistaSlug: artistaSlug,
      artistaNombre: artistaNombre,
      artistaFoto: foto,
      viewsCount: vistas,
      esFavorito: false,
      esDePrueba: esDePrueba,
      creadoEn: DateTime(2025),
    );

Widget _en(Widget w) =>
    covbApp(Scaffold(body: SingleChildScrollView(child: w)));

void main() {
  group('ArtistTile', () {
    testWidgets('con slug muestra "Ver perfil" y navega al perfil',
        (tester) async {
      await tester
          .pumpWidget(_en(ArtistTile(artwork: _obra(artistaSlug: 'ana-diaz'))));
      expect(find.text('Ver perfil'), findsOneWidget);
      expect(find.text('A'), findsOneWidget, reason: 'inicial en mayúscula');
      await tester.tap(find.text('CREADA POR'));
      await tester.pumpAndSettle();
      expect(find.text('ruta: /artistas/ana-diaz'), findsOneWidget);
    });

    testWidgets('sin slug no hay enlace ni flecha', (tester) async {
      await tester.pumpWidget(_en(ArtistTile(artwork: _obra())));
      expect(find.text('Ver perfil'), findsNothing);
      await tester.tap(find.text('CREADA POR'));
      await tester.pumpAndSettle();
      expect(find.textContaining('ruta:'), findsNothing);
    });

    testWidgets('sin nombre usa "?" como inicial', (tester) async {
      await tester
          .pumpWidget(_en(ArtistTile(artwork: _obra(artistaNombre: ''))));
      expect(find.text('?'), findsOneWidget);
    });

    testWidgets('con foto no pinta la inicial', (tester) async {
      await tester.pumpWidget(
          _en(ArtistTile(artwork: _obra(foto: 'http://localhost/foto.png'))));
      expect(find.text('A'), findsNothing);
    });
  });

  group('DescriptionBlock', () {
    testWidgets('texto corto: sin botón Ver más', (tester) async {
      await tester.pumpWidget(_en(const DescriptionBlock(text: 'Corta')));
      expect(find.text('Corta'), findsOneWidget);
      expect(find.text('Ver más'), findsNothing);
    });

    testWidgets('texto largo: se pliega y se expande', (tester) async {
      final largo = 'palabra ' * 60;
      await tester.pumpWidget(_en(DescriptionBlock(text: largo)));
      Text texto() => tester.widget<Text>(find.text(largo));
      expect(texto().maxLines, 5);
      await tester.tap(find.text('Ver más'));
      await tester.pumpAndSettle();
      expect(texto().maxLines, isNull);
      expect(find.text('Ver menos'), findsOneWidget);
      await tester.tap(find.text('Ver menos'));
      await tester.pumpAndSettle();
      expect(texto().maxLines, 5);
    });
  });

  group('DetailHeader', () {
    testWidgets('disponible con precio y una vista', (tester) async {
      await tester.pumpWidget(_en(DetailHeader(
          artwork: _obra(precio: 2500000, vistas: 1, titulo: 'Sol'))));
      expect(find.text('Disponible'), findsOneWidget);
      expect(find.text('Pintura'), findsOneWidget);
      expect(find.text('1 vista'), findsOneWidget);
      expect(find.text('Sol'), findsOneWidget);
      expect(find.textContaining(r'$2.500.000', findRichText: true),
          findsOneWidget);
      expect(find.text('Obra de prueba del piloto'), findsNothing);
    });

    testWidgets('una obra de prueba del piloto lo dice junto al estado (V-0036)',
        (tester) async {
      await tester.pumpWidget(_en(DetailHeader(artwork: _obra(esDePrueba: true))));
      expect(find.text('Obra de prueba del piloto'), findsOneWidget);
    });

    testWidgets('sin precio avisa que es de exhibición, vistas en plural',
        (tester) async {
      await tester.pumpWidget(
          _en(DetailHeader(artwork: _obra(vistas: 5, categoria: ''))));
      expect(find.text('5 vistas'), findsOneWidget);
      expect(
          find.text('Obra en exhibición — no está a la venta'), findsOneWidget);
      expect(find.text('Pintura'), findsNothing);
    });

    testWidgets('estados en subasta y vendida', (tester) async {
      await tester
          .pumpWidget(_en(DetailHeader(artwork: _obra(estado: 'en_subasta'))));
      expect(find.text('En subasta'), findsOneWidget);
      await tester
          .pumpWidget(_en(DetailHeader(artwork: _obra(estado: 'vendida'))));
      expect(find.text('Vendida'), findsOneWidget);
    });
  });

  group('FactsGrid', () {
    testWidgets('muestra solo los datos presentes', (tester) async {
      await tester.pumpWidget(_en(FactsGrid(
        artwork: _obra(tecnica: 'Tamo', dimensiones: '50 x 70', anio: 2020),
      )));
      expect(find.text('Ficha técnica'), findsOneWidget);
      for (final t in ['Categoría', 'Técnica', 'Dimensiones', 'Año']) {
        expect(find.text(t), findsOneWidget);
      }
      expect(find.text('Tamo'), findsOneWidget);
      expect(find.text('50 x 70'), findsOneWidget);
      expect(find.text('2020'), findsOneWidget);
    });

    testWidgets('sin datos no pinta nada', (tester) async {
      await tester.pumpWidget(_en(FactsGrid(artwork: _obra(categoria: ''))));
      expect(find.text('Ficha técnica'), findsNothing);
    });

    testWidgets('técnica y dimensiones vacías se omiten', (tester) async {
      await tester.pumpWidget(
          _en(FactsGrid(artwork: _obra(tecnica: '', dimensiones: ''))));
      expect(find.text('Técnica'), findsNothing);
      expect(find.text('Dimensiones'), findsNothing);
      expect(find.text('Categoría'), findsOneWidget);
    });
  });

  group('ErrorView y LoadingView', () {
    testWidgets('ErrorView muestra el mensaje con el título Detalle',
        (tester) async {
      await tester.pumpWidget(covbApp(const ErrorView(message: 'Sin red')));
      expect(find.text('Detalle'), findsOneWidget);
      expect(find.text('Sin red'), findsOneWidget);
      expect(find.byIcon(Icons.error_outline), findsOneWidget);
    });

    testWidgets('LoadingView muestra un indicador', (tester) async {
      // Instancia en tiempo de ejecución (con llave): una instancia `const` se crea al compilar y la cobertura del
      // constructor dependía de cómo se juntan los procesos de la suite completa
      await tester.pumpWidget(covbApp(LoadingView(key: UniqueKey())));
      expect(find.byType(CircularProgressIndicator), findsOneWidget);
    });
  });

  group('imágenes de relleno', () {
    testWidgets('vacío, error y cargando', (tester) async {
      await tester.pumpWidget(covbApp(const Column(children: [
        SizedBox(height: 60, child: ImageEmpty()),
        SizedBox(height: 60, child: ImageError()),
        SizedBox(height: 60, child: ImagePlaceholder()),
      ])));
      expect(find.byIcon(Icons.palette_outlined), findsOneWidget);
      expect(find.byIcon(Icons.image_outlined), findsOneWidget);
      expect(find.byType(CircularProgressIndicator), findsOneWidget);
    });
  });

  group('PageDots', () {
    testWidgets('pinta un punto por imagen y avisa cuál se tocó',
        (tester) async {
      final tocados = <int>[];
      await tester.pumpWidget(covbApp(Scaffold(
        body: PageDots(count: 3, activeIndex: 1, onTap: tocados.add),
      )));
      final puntos = find.byType(AnimatedContainer);
      expect(puntos, findsNWidgets(3));
      // El punto activo es más ancho (20 contra 8, más 6 de margen).
      expect(tester.getSize(puntos.at(1)).width, 26);
      expect(tester.getSize(puntos.at(0)).width, 14);
      await tester.tap(puntos.at(2));
      expect(tocados, [2]);
    });
  });

  group('ShareOption y ZoomButton', () {
    testWidgets('ShareOption muestra etiqueta y responde al toque',
        (tester) async {
      var n = 0;
      await tester.pumpWidget(covbApp(Scaffold(
        body: ShareOption(
            icon: Icons.link,
            label: 'Enlace',
            color: Colors.red,
            onTap: () => n++),
      )));
      await tester.tap(find.text('Enlace'));
      expect(n, 1);
    });

    testWidgets('ZoomButton: TalkBack anuncia qué hace y el doble toque abre el zoom',
        (tester) async {
      final semantica = tester.ensureSemantics();
      var n = 0;
      await tester
          .pumpWidget(covbApp(Scaffold(body: ZoomButton(onTap: () => n++))));
      expect(
        tester.getSemantics(find.byType(ZoomButton)),
        matchesSemantics(
          label: 'Ver la imagen en pantalla completa',
          isButton: true,
          hasTapAction: true,
        ),
      );
      tester.semantics.tap(find.semantics.byLabel('Ver la imagen en pantalla completa'));
      expect(n, 1);
      semantica.dispose();
    });

    testWidgets('ZoomButton responde al toque', (tester) async {
      var n = 0;
      await tester
          .pumpWidget(covbApp(Scaffold(body: ZoomButton(onTap: () => n++))));
      await tester.tap(find.text('Ver'));
      expect(n, 1);
    });
  });

  group('GalleryHeader', () {
    Widget app(ArtworkModel a,
            {int activa = 0, VoidCallback? onTap, ValueChanged<int>? onDot}) =>
        covbApp(Scaffold(
          body: SizedBox(
            height: 400,
            child: GalleryHeader(
              artwork: a,
              imagenActiva: activa,
              onTap: onTap ?? () {},
              onDotTap: onDot ?? (_) {},
            ),
          ),
        ));

    testWidgets('sin imágenes muestra el relleno y el botón de zoom',
        (tester) async {
      var zoom = 0;
      await tester.pumpWidget(app(_obra(), onTap: () => zoom++));
      expect(find.byType(ImageEmpty), findsOneWidget);
      expect(find.byType(PageDots), findsNothing);
      await tester.tap(find.byType(ZoomButton));
      expect(zoom, 1);
    });

    testWidgets('para TalkBack la imagen es una imagen con el título, no un botón sin nombre',
        (tester) async {
      final semantica = tester.ensureSemantics();
      await tester.pumpWidget(app(
        _obra(imagenes: const ['http://localhost/a.png']),
      ));
      expect(find.bySemanticsLabel('Imagen de «Máscara»'), findsOneWidget);
      expect(
        tester.getSemantics(find.bySemanticsLabel('Imagen de «Máscara»')),
        matchesSemantics(label: 'Imagen de «Máscara»', isImage: true),
      );

      await tester.pumpWidget(app(_obra()));
      expect(
        tester.getSemantics(find.bySemanticsLabel('«Máscara» no tiene imágenes')),
        matchesSemantics(label: '«Máscara» no tiene imágenes'),
      );
      semantica.dispose();
    });

    testWidgets('con varias imágenes muestra los puntos de página',
        (tester) async {
      final dots = <int>[];
      await tester.pumpWidget(app(
        _obra(imagenes: const [
          'http://localhost/a.png',
          'http://localhost/b.png'
        ]),
        onDot: dots.add,
      ));
      expect(find.byType(ImageEmpty), findsNothing);
      expect(find.byType(PageDots), findsOneWidget);
      await tester.tap(find.byType(AnimatedContainer).last);
      expect(dots, [1]);
    });
  });

  group('ZoomGallery', () {
    testWidgets('muestra el contador y avisa del cambio de página',
        (tester) async {
      final cambios = <int>[];
      final ctrl = PageController();
      await tester.pumpWidget(covbApp(ZoomGallery(
        images: const ['http://localhost/a.png', 'http://localhost/b.png'],
        controller: ctrl,
        initialIndex: 0,
        onPageChanged: cambios.add,
      )));
      expect(find.text('1 / 2'), findsOneWidget);
      await tester.drag(find.byType(PageView), const Offset(-600, 0));
      await tester.pump(const Duration(milliseconds: 500));
      await tester.pump(const Duration(milliseconds: 500));
      expect(find.text('2 / 2'), findsOneWidget);
      expect(cambios, [1]);
    });
  });
}
