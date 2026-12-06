import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:narino_cultura/core/network/api_error.dart';
import 'package:narino_cultura/core/providers/theme_provider.dart';
import 'package:narino_cultura/core/providers/user_role_provider.dart';
import 'package:narino_cultura/features/artworks/domain/artwork_model.dart';
import 'package:narino_cultura/features/artworks/domain/artwork_state.dart';
import 'package:narino_cultura/features/artworks/presentation/providers/artwork_provider.dart';
import 'package:narino_cultura/features/events/domain/event_model.dart';
import 'package:narino_cultura/features/home/presentation/screens/home_screen.dart';
import 'package:narino_cultura/features/home/presentation/screens/home_screen/agenda_section.dart';
import 'package:narino_cultura/features/home/presentation/screens/home_screen/cart_header_action.dart';
import 'package:narino_cultura/features/home/presentation/screens/home_screen/disciplines_carousel.dart';
import 'package:narino_cultura/features/home/presentation/screens/home_screen/featured_strip.dart';
import 'package:narino_cultura/features/home/presentation/screens/home_screen/hero_image.dart';
import 'package:narino_cultura/features/home/presentation/screens/home_screen/hero_section.dart';
import 'package:narino_cultura/features/home/presentation/screens/home_screen/home_connection_banner.dart';
import 'package:narino_cultura/features/home/presentation/screens/home_screen/notifications_header_action.dart';
import 'package:narino_cultura/features/home/presentation/screens/home_screen/theme_header_action.dart';
import 'package:narino_cultura/features/marketplace/domain/cart_item_model.dart';
import 'package:narino_cultura/features/marketplace/domain/marketplace_state.dart';
import 'package:narino_cultura/features/marketplace/presentation/providers/cart_provider.dart';
import 'package:narino_cultura/features/notifications/presentation/providers/notifications_provider.dart';

import '../../../../support/covb_app.dart';
import '../../../../support/covb_artwork_notifier.dart';
import '../../../../support/covb_cart_notifier.dart';
import '../../../../support/imagen_respaldo.dart';
import '../../../../support/test_helpers.dart';

EventModel _evento(String id, DateTime fecha,
        {String? descripcion, String lugar = 'Plaza del Carnaval'}) =>
    EventModel(
      id: id,
      nombre: 'Evento $id',
      tipo: 'concierto',
      fecha: fecha,
      lugar: lugar,
      descripcion: descripcion,
      artistasRelacionados: const [],
      esDestacado: false,
      esPasado: false,
      estaSuscrito: false,
    );

void main() {
  late CovbArtworkNotifier artworks;

  Future<void> abrir(
    WidgetTester tester, {
    Widget? hijo,
    String? rol,
    List<ArtworkModel> obras = const [],
    List<EventModel> eventos = const [],
    Object? errorObras,
    Object? errorEventos,
    List<CategoryModel>? categorias,
    Object? errorCategorias,
    CartState carrito = const CartState(),
    int sinLeer = 0,
    ThemeData? tema,
  }) async {
    artworks = CovbArtworkNotifier(const ArtworkState());
    tester.view.physicalSize = const Size(360, 4000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(covbApp(
      Scaffold(
        body: SingleChildScrollView(child: hijo ?? const SizedBox()),
      ),
      theme: tema,
      overrides: [
        artworkProvider.overrideWith((_) => artworks),
        categoriesProvider.overrideWith((ref) async {
          if (errorCategorias != null) throw errorCategorias;
          return categorias ?? const <CategoryModel>[];
        }),
        currentUserRoleProvider.overrideWith((ref) async => rol),
        cartProvider.overrideWith((_) => CovbCartNotifier(inicial: carrito)),
        unreadNotificationsCountProvider.overrideWith((ref) async => sinLeer),
        homeFeaturedArtworksProvider.overrideWith((ref, limit) async {
          if (errorObras != null) throw errorObras;
          return obras;
        }),
        homeUpcomingEventsProvider.overrideWith((ref, limit) async {
          if (errorEventos != null) throw errorEventos;
          return eventos;
        }),
      ],
    ));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
  }

  group('FeaturedStrip y FeaturedArtworkTile', () {
    testWidgets('sin obras no ocupa espacio', (tester) async {
      await abrir(tester, hijo: const FeaturedStrip());
      expect(find.text('Obras destacadas'), findsNothing);
    });

    testWidgets('con obras las lista con artista y precio', (tester) async {
      await abrir(
        tester,
        hijo: const FeaturedStrip(),
        obras: [
          testArtwork(id: '1', titulo: 'Máscara', artistaNombre: 'Ana', precio: 1250000),
          testArtwork(id: '2', titulo: 'Sin precio'),
        ],
      );
      expect(find.text('Obras destacadas'), findsOneWidget);
      expect(find.text('Máscara'), findsOneWidget);
      expect(find.text('Ana'), findsWidgets);
      expect(find.text(r'$1.250.000'), findsOneWidget);
      expect(find.text('Sin precio'), findsOneWidget);
    });

    testWidgets('tocar una obra abre su detalle', (tester) async {
      await abrir(tester,
          hijo: const FeaturedStrip(),
          obras: [testArtwork(id: '9', titulo: 'Máscara')]);
      await tester.tap(find.text('Máscara'));
      await tester.pumpAndSettle();
      expect(find.text('ruta: /artworks/9'), findsOneWidget);
    });

    testWidgets('Ver todo lleva al catálogo', (tester) async {
      await abrir(tester,
          hijo: const FeaturedStrip(), obras: [testArtwork(id: '1')]);
      await tester.tap(find.text('Ver todo'));
      await tester.pumpAndSettle();
      expect(find.text('ruta: /catalog'), findsOneWidget);
    });

    testWidgets('con imagen intenta cargarla sin romper el layout',
        (tester) async {
      await abrir(tester,
          hijo: const FeaturedStrip(),
          obras: [
            testArtwork(id: '1', imagenes: const ['http://localhost/a.png'])
          ]);
      expect(find.text('Obra de prueba'), findsOneWidget);
    });
  });

  group('HeroSection', () {
    Future<void> hero(WidgetTester tester, {String? rol}) => abrir(
          tester,
          rol: rol,
          hijo: const HeroSection(),
        );

    testWidgets('sin «Ver catálogo» ni «Ver eventos»: repetían la barra de abajo', (tester) async {
      await hero(tester, rol: 'comprador');
      expect(find.text('Ver catálogo'), findsNothing);
      expect(find.text('Ver eventos'), findsNothing);
      expect(find.byType(ElevatedButton), findsNothing);
    });

    testWidgets('el artista publica obras', (tester) async {
      await hero(tester, rol: 'artista');
      await tester.tap(find.text('Publicar una obra'));
      await tester.pumpAndSettle();
      expect(find.text('ruta: /artworks/publish'), findsOneWidget);
    });

    for (final rol in ['gestor', 'admin']) {
      testWidgets('el $rol publica eventos', (tester) async {
        await hero(tester, rol: rol);
        await tester.tap(find.text('Publicar un evento'));
        await tester.pumpAndSettle();
        expect(find.text('ruta: /events/new'), findsOneWidget);
      });
    }

    testWidgets('en modo oscuro el título lleva degradado', (tester) async {
      await abrir(tester,
          hijo: const HeroSection(),
          tema: ThemeData.dark());
      expect(find.byType(ShaderMask), findsWidgets);
      expect(find.textContaining('cultura viva de Nariño'), findsOneWidget);
    });
  });

  group('HeroImage', () {
    testWidgets('sin obras con imagen muestra el marcador', (tester) async {
      await abrir(tester,
          hijo: const HeroImage(), obras: [testArtwork(id: '1')]);
      expect(find.textContaining('CARNAVAL DE NEGROS Y BLANCOS'), findsOneWidget);
    });

    testWidgets('con una obra con imagen la destaca y abre su detalle',
        (tester) async {
      await abrir(
        tester,
        hijo: const HeroImage(),
        obras: [
          testArtwork(id: '1'),
          testArtwork(
              id: '2',
              titulo: 'La destacada',
              artistaNombre: 'Ana',
              imagenes: const ['http://localhost/a.png']),
        ],
      );
      expect(find.text('OBRA DESTACADA'), findsOneWidget);
      expect(find.text('La destacada'), findsOneWidget);
      await tester.tap(find.text('La destacada'));
      await tester.pumpAndSettle();
      expect(find.text('ruta: /artworks/2'), findsOneWidget);
    });

    testWidgets('6-dic: la foto se ve completa sobre la misma foto desenfocada, sin taparla con el título',
        (tester) async {
      await abrir(
        tester,
        hijo: const HeroImage(),
        obras: [
          testArtwork(id: '2', titulo: 'Jarrón', imagenes: const ['http://localhost/a.png']),
        ],
      );
      final respaldos = RespaldosDeImagen(tester);
      await respaldos.mostrar(respaldos.cargada);
      final fotos = tester
          .widgetList<DecoratedBox>(find.byWidgetPredicate((w) =>
              w is DecoratedBox && w.decoration is BoxDecoration && (w.decoration as BoxDecoration).image != null))
          .map((c) => (c.decoration as BoxDecoration).image!.fit)
          .toList();
      expect(fotos, [BoxFit.cover, BoxFit.contain]);
      final desenfoque = tester.widget<ImageFiltered>(find.byType(ImageFiltered));
      expect(desenfoque.imageFilter, isNotNull);
      final completa = find.ancestor(
          of: find.byWidgetPredicate((w) =>
              w is DecoratedBox && (w.decoration as BoxDecoration?)?.image?.fit == BoxFit.contain),
          matching: find.byType(Padding)).first;
      expect(tester.widget<Padding>(completa).padding,
          const EdgeInsets.fromLTRB(16, 16, 16, kPieObraDestacada));
    });
  });

  group('HomeConnectionBanner', () {
    testWidgets('con error de texto lo muestra y Reintentar avisa',
        (tester) async {
      var n = 0;
      await abrir(tester,
          hijo: HomeConnectionBanner(onRetry: () => n++),
          errorObras: 'Servidor caído',
          errorEventos: 'Servidor caído');
      expect(find.text('Servidor caído'), findsOneWidget);
      await tester.tap(find.text('Reintentar'));
      expect(n, 1);
    });

    testWidgets('con otro tipo de error usa el mensaje de sin conexión',
        (tester) async {
      await abrir(tester,
          hijo: HomeConnectionBanner(onRetry: () {}),
          errorObras: Exception('x'),
          errorEventos: Exception('y'));
      expect(find.text(ApiError.sinConexion), findsOneWidget);
    });

    testWidgets('si falla una sola sección no aparece', (tester) async {
      await abrir(tester,
          hijo: HomeConnectionBanner(onRetry: () {}), errorObras: 'x');
      expect(find.text('Reintentar'), findsNothing);
    });
  });

  group('AgendaSection', () {
    final hoy = DateTime.now();
    final dentroDeUnosDias = DateTime(hoy.year, hoy.month, hoy.day, 18)
        .add(const Duration(days: 2));

    testWidgets('muestra el mes actual y navega entre meses', (tester) async {
      await abrir(tester, hijo: const AgendaSection());
      const meses = [
        'Enero', 'Febrero', 'Marzo', 'Abril', 'Mayo', 'Junio', 'Julio',
        'Agosto', 'Septiembre', 'Octubre', 'Noviembre', 'Diciembre'
      ];
      expect(find.text('${meses[hoy.month - 1]} ${hoy.year}'), findsOneWidget);
      await tester.tap(find.byTooltip('Mes siguiente'));
      await tester.pump();
      final sig = DateTime(hoy.year, hoy.month + 1);
      expect(find.text('${meses[sig.month - 1]} ${sig.year}'), findsOneWidget);
      await tester.tap(find.byTooltip('Mes anterior'));
      await tester.tap(find.byTooltip('Mes anterior'));
      await tester.pump();
      final ant = DateTime(hoy.year, hoy.month - 1);
      expect(find.text('${meses[ant.month - 1]} ${ant.year}'), findsOneWidget);
    });

    testWidgets('mientras carga muestra el indicador', (tester) async {
      await tester.pumpWidget(covbApp(
        const Scaffold(body: SingleChildScrollView(child: AgendaSection())),
        overrides: [
          homeUpcomingEventsProvider.overrideWith(
              (ref, limit) => Future<List<EventModel>>.delayed(
                  const Duration(seconds: 5), () => const [])),
        ],
      ));
      await tester.pump();
      expect(find.byType(CircularProgressIndicator), findsOneWidget);
      await tester.pump(const Duration(seconds: 6));
    });

    testWidgets('si no se pudo cargar lo explica', (tester) async {
      await abrir(tester,
          hijo: const AgendaSection(), errorEventos: 'Sin red');
      expect(find.textContaining('No pudimos cargar la agenda'), findsOneWidget);
    });

    testWidgets('sin eventos el día lo dice y no ofrece próximos',
        (tester) async {
      await abrir(tester, hijo: const AgendaSection());
      expect(find.textContaining('No hay eventos este día'), findsOneWidget);
      expect(find.text('Próximamente'), findsNothing);
    });

    testWidgets('lista los eventos del día elegido y abre uno', (tester) async {
      final inicioHoy = DateTime(hoy.year, hoy.month, hoy.day, 20);
      await abrir(tester,
          hijo: const AgendaSection(),
          eventos: [
            _evento('a', inicioHoy, descripcion: 'Noche de música'),
            _evento('b', inicioHoy, lugar: 'Teatro Imperial'),
          ]);
      expect(find.text('Evento a'), findsOneWidget);
      expect(find.text('Noche de música'), findsOneWidget);
      expect(find.text('Teatro Imperial'), findsOneWidget,
          reason: 'sin descripción se muestra el lugar');
      await tester.tap(find.text('Evento a'));
      await tester.pumpAndSettle();
      expect(find.text('ruta: /events/a'), findsOneWidget);
    });

    testWidgets('un día sin eventos propone los próximos', (tester) async {
      await abrir(tester,
          hijo: const AgendaSection(),
          eventos: [_evento('f', dentroDeUnosDias)]);
      expect(find.textContaining('No hay eventos este día'), findsOneWidget);
      expect(find.text('Próximamente'), findsOneWidget);
      expect(find.text('Evento f'), findsOneWidget);
    });

    testWidgets('elegir un día con eventos cambia la lista', (tester) async {
      // Se evita que el día caiga en otro mes: se usa el día 15 del mes actual
      // si no es hoy, o el 16 en caso contrario.
      final dia = hoy.day == 15 ? 16 : 15;
      final fecha = DateTime(hoy.year, hoy.month, dia, 10);
      await abrir(tester,
          hijo: const AgendaSection(), eventos: [_evento('x', fecha)]);
      await tester.tap(find.bySemanticsLabel(RegExp('^$dia de .*con eventos')));
      await tester.pump();
      expect(find.text('Evento x'), findsOneWidget);
      expect(find.textContaining('Eventos del $dia de'), findsOneWidget);
    });

    testWidgets('Ver agenda completa lleva a eventos', (tester) async {
      await abrir(tester, hijo: const AgendaSection());
      await tester.tap(find.text('Ver agenda completa →'));
      await tester.pumpAndSettle();
      expect(find.text('ruta: /events'), findsOneWidget);
    });
  });

  group('DisciplinesCarousel', () {
    Future<void> tocarDisciplina(
        WidgetTester tester, String titulo, int pagina) async {
      for (var i = 0; i < pagina; i++) {
        await tester.drag(find.byType(PageView), const Offset(-400, 0));
        await tester.pumpAndSettle();
      }
      await tester.tap(find.text(titulo));
      await tester.pumpAndSettle();
    }

    testWidgets('muestra la primera disciplina y cambia con el deslizamiento',
        (tester) async {
      await abrir(tester, hijo: const DisciplinesCarousel());
      expect(find.text('Artesanos & Plásticos'), findsOneWidget);
      await tester.drag(find.byType(PageView), const Offset(-400, 0));
      await tester.pumpAndSettle();
      expect(find.text('Músicos & Sonido'), findsOneWidget);
    });

    testWidgets('Artesanos limpia la categoría y abre el catálogo',
        (tester) async {
      await abrir(tester, hijo: const DisciplinesCarousel());
      await tester.tap(find.text('Artesanos & Plásticos'));
      await tester.pumpAndSettle();
      expect(artworks.llamadas, ['setCategoria:null']);
      expect(find.text('ruta: /catalog'), findsOneWidget);
    });

    testWidgets('Músicos abre el listado de músicos', (tester) async {
      await abrir(tester, hijo: const DisciplinesCarousel());
      await tester.drag(find.byType(PageView), const Offset(-400, 0));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Músicos & Sonido'));
      await tester.pumpAndSettle();
      expect(find.text('ruta: /musicians'), findsOneWidget);
    });

    testWidgets('Fotógrafos filtra el catálogo por la categoría de foto',
        (tester) async {
      await abrir(tester,
          hijo: const DisciplinesCarousel(),
          categorias: const [
            CategoryModel(id: 1, name: 'Pintura', slug: 'p'),
            CategoryModel(id: 4, name: 'Fotografía', slug: 'f'),
          ]);
      await tocarDisciplina(tester, 'Fotógrafos', 2);
      expect(artworks.llamadas, ['setCategoria:4']);
      expect(find.text('ruta: /catalog'), findsOneWidget);
    });

    testWidgets('Fotógrafos sin categoría de foto abre el catálogo completo',
        (tester) async {
      await abrir(tester,
          hijo: const DisciplinesCarousel(),
          categorias: const [CategoryModel(id: 1, name: 'Pintura', slug: 'p')]);
      await tocarDisciplina(tester, 'Fotógrafos', 2);
      expect(artworks.llamadas, ['setCategoria:null']);
      expect(find.text('ruta: /catalog'), findsOneWidget);
    });

    testWidgets('Fotógrafos con las categorías caídas abre el catálogo igual',
        (tester) async {
      await abrir(tester,
          hijo: const DisciplinesCarousel(), errorCategorias: 'x');
      await tocarDisciplina(tester, 'Fotógrafos', 2);
      expect(artworks.llamadas, ['setCategoria:null']);
      expect(find.text('ruta: /catalog'), findsOneWidget);
    });

    testWidgets('Subastas abre las subastas', (tester) async {
      await abrir(tester, hijo: const DisciplinesCarousel());
      await tocarDisciplina(tester, 'Subastas en vivo', 3);
      expect(find.text('ruta: /auctions'), findsOneWidget);
    });

    testWidgets('con animaciones reducidas los indicadores no animan',
        (tester) async {
      await tester.pumpWidget(MediaQuery(
        data: const MediaQueryData(disableAnimations: true),
        child: covbApp(
          const Scaffold(body: SingleChildScrollView(child: DisciplinesCarousel())),
          overrides: [
            artworkProvider.overrideWith((_) => CovbArtworkNotifier(const ArtworkState())),
            categoriesProvider.overrideWith((ref) async => const []),
          ],
        ),
      ));
      await tester.pump();
      expect(find.text('Disciplinas'), findsOneWidget);
    });
  });

  group('acciones del encabezado', () {
    testWidgets('V-0035: el administrador no ve el carrito', (tester) async {
      await abrir(tester, hijo: const CartHeaderAction(), rol: 'admin');
      expect(find.byTooltip('Carrito'), findsNothing);
    });

    testWidgets('el carrito muestra la cantidad y abre el carrito',
        (tester) async {
      await abrir(
        tester,
        hijo: const CartHeaderAction(),
        carrito: const CartState(items: [
          CartItemModel(
              id: '1', obraId: '1', obraTitulo: 'a', artistaNombre: 'b', precio: 1),
          CartItemModel(
              id: '2', obraId: '2', obraTitulo: 'a', artistaNombre: 'b', precio: 1),
        ]),
      );
      expect(find.text('2'), findsOneWidget);
      await tester.tap(find.byTooltip('Carrito'));
      await tester.pumpAndSettle();
      expect(find.text('ruta: /marketplace/cart'), findsOneWidget);
    });

    testWidgets('notificaciones muestra las no leídas y abre la bandeja',
        (tester) async {
      await abrir(tester, hijo: const NotificationsHeaderAction(), sinLeer: 5);
      expect(find.text('5'), findsOneWidget);
      await tester.tap(find.byTooltip('Notificaciones'));
      await tester.pumpAndSettle();
      expect(find.text('ruta: /notifications'), findsOneWidget);
    });

    testWidgets('el botón de tema alterna claro y oscuro', (tester) async {
      await abrir(tester, hijo: const ThemeHeaderAction(), tema: ThemeData.dark());
      expect(find.byTooltip('Cambiar a modo claro'), findsOneWidget);
      await tester.tap(find.byTooltip('Cambiar a modo claro'));
      await tester.pump();
      final c = ProviderScope.containerOf(
          tester.element(find.byType(ThemeHeaderAction)));
      expect(c.read(themeModeProvider), ThemeMode.light);
    });

    testWidgets('en modo claro ofrece pasar a oscuro', (tester) async {
      await abrir(tester, hijo: const ThemeHeaderAction());
      expect(find.byTooltip('Cambiar a modo oscuro'), findsOneWidget);
    });
  });
}
