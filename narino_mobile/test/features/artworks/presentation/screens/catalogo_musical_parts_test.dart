import 'dart:async';

import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:narino_cultura/features/artworks/presentation/screens/catalog_screen/anadir_obra_sheet.dart';
import 'package:narino_cultura/features/artworks/presentation/screens/catalog_screen/catalogo_musical_body.dart';
import 'package:narino_cultura/features/artworks/presentation/screens/catalog_screen/catalogo_musical_footer.dart';
import 'package:narino_cultura/features/artworks/presentation/screens/catalog_screen/catalogo_tipo_selector.dart';
import 'package:narino_cultura/features/artworks/presentation/screens/catalog_screen/obra_musical_catalogo_card.dart';
import 'package:narino_cultura/core/providers/user_role_provider.dart';
import 'package:narino_cultura/features/musicians/domain/obra_musical_catalogo.dart';
import 'package:narino_cultura/features/musicians/presentation/providers/catalogo_musical_provider.dart';
import 'package:narino_cultura/features/musicians/presentation/providers/musician_provider.dart';

import '../../../../support/cobd_canales.dart';
import '../../../../support/cobd_musicos.dart';
import '../../../../support/covb_app.dart';

/// Notificador que solo anota lo que le piden: así se ve qué acción dispara cada botón.
class _Grabador extends CatalogoMusicalNotifier {
  _Grabador(super.repo);

  final llamadas = <String>[];

  @override
  Future<void> load() async => llamadas.add('load');

  @override
  Future<void> loadMore() async => llamadas.add('loadMore');
}

void main() {
  late _Grabador grabador;

  Widget sliver(Widget Function(CatalogoMusicalState) hijo,
      CatalogoMusicalState s) {
    return covbApp(
      Scaffold(body: CustomScrollView(slivers: [hijo(s)])),
      overrides: [
        catalogoMusicalProvider.overrideWith((_) {
          grabador = _Grabador(CobdRepoMusicos());
          grabador.llamadas.clear(); // la carga del constructor no cuenta
          return grabador;
        }),
      ],
    );
  }

  Widget caja(Widget hijo) =>
      sliver((_) => SliverToBoxAdapter(child: hijo), const CatalogoMusicalState());

  group('CatalogoMusicalBody', () {
    testWidgets('cargando sin obras: indicador de carga', (tester) async {
      await tester.pumpWidget(sliver((s) => CatalogoMusicalBody(state: s),
          const CatalogoMusicalState(isLoading: true)));
      expect(find.byType(CircularProgressIndicator), findsOneWidget);
    });

    testWidgets('error sin obras: el mensaje y Reintentar vuelve a cargar',
        (tester) async {
      await tester.pumpWidget(sliver((s) => CatalogoMusicalBody(state: s),
          const CatalogoMusicalState(errorMessage: 'Sin conexión')));
      expect(find.text('No pudimos cargar las obras musicales'), findsOneWidget);
      expect(find.text('Sin conexión'), findsOneWidget);
      await tester.tap(find.text('Reintentar'));
      expect(grabador.llamadas, ['load']);
    });

    testWidgets('vacío: sin búsqueda invita a esperar; con búsqueda sugiere otra',
        (tester) async {
      await tester.pumpWidget(sliver((s) => CatalogoMusicalBody(state: s),
          const CatalogoMusicalState()));
      expect(find.text('Aún no hay obras musicales'), findsOneWidget);
      await tester.pumpWidget(const SizedBox());
      await tester.pumpWidget(sliver((s) => CatalogoMusicalBody(state: s),
          const CatalogoMusicalState(search: 'zzz')));
      expect(find.text('Nada con esa búsqueda'), findsOneWidget);
      expect(find.text('Prueba con otro título o con el nombre del músico.'),
          findsOneWidget);
    });

    testWidgets('lista las obras en el orden recibido, cada una con su músico',
        (tester) async {
      await tester.pumpWidget(sliver(
          (s) => CatalogoMusicalBody(state: s),
          CatalogoMusicalState(obras: [
            cobdObraCatalogo(id: 'a', title: 'Bambuco nuevo', musico: 'Lucía'),
            cobdObraCatalogo(id: 'b', title: 'Sanjuanito', musico: 'Banda'),
          ])));
      final nuevo = tester.getTopLeft(find.text('Bambuco nuevo'));
      final viejo = tester.getTopLeft(find.text('Sanjuanito'));
      expect(nuevo.dy, lessThan(viejo.dy));
      expect(find.text('Lucía'), findsOneWidget);
      expect(find.text('Banda'), findsOneWidget);
    });

    testWidgets('con un error pero ya con obras, sigue mostrando las obras',
        (tester) async {
      await tester.pumpWidget(sliver(
          (s) => CatalogoMusicalBody(state: s),
          CatalogoMusicalState(
              obras: [cobdObraCatalogo()], errorMessage: 'Se cayó')));
      expect(find.text('Canción del Galeras'), findsOneWidget);
      expect(find.text('No pudimos cargar las obras musicales'), findsNothing);
    });
  });

  group('CatalogoMusicalFooter', () {
    Widget pie(CatalogoMusicalState s) => sliver(
        (s) => SliverToBoxAdapter(child: CatalogoMusicalFooter(state: s)), s);

    testWidgets('sin obras o cargando la primera página no muestra nada',
        (tester) async {
      await tester.pumpWidget(pie(const CatalogoMusicalState()));
      expect(find.byType(Text), findsNothing);
      await tester.pumpWidget(pie(CatalogoMusicalState(
          obras: [cobdObraCatalogo()], isLoading: true, page: 2)));
      expect(find.byType(Text), findsNothing);
    });

    testWidgets('cargando la siguiente página: indicador', (tester) async {
      await tester.pumpWidget(pie(CatalogoMusicalState(
          obras: [cobdObraCatalogo()], isLoadingMore: true)));
      expect(find.byType(CircularProgressIndicator), findsOneWidget);
    });

    testWidgets('si falla la siguiente página, Reintentar la vuelve a pedir',
        (tester) async {
      await tester.pumpWidget(pie(CatalogoMusicalState(
          obras: [cobdObraCatalogo()], errorMessage: 'Sin red', hasMore: true)));
      expect(find.text('No se pudieron cargar más obras. Sin red'),
          findsOneWidget);
      await tester.tap(find.text('Reintentar'));
      expect(grabador.llamadas, ['loadMore']);
    });

    testWidgets('al final de varias páginas lo dice con el total; en una sola página, nada',
        (tester) async {
      await tester.pumpWidget(pie(CatalogoMusicalState(
          obras: [cobdObraCatalogo()], page: 2, total: 21)));
      expect(find.text('Llegaste al final · 21 obras musicales'), findsOneWidget);
      await tester.pumpWidget(pie(CatalogoMusicalState(
          obras: [cobdObraCatalogo()], page: 1, total: 1)));
      expect(find.byType(Text), findsNothing);
    });
  });

  group('ObraMusicalCatalogoCard', () {
    testWidgets('muestra el músico, la fecha de llegada y la obra; tocar el músico abre su perfil',
        (tester) async {
      await tester.pumpWidget(caja(ObraMusicalCatalogoCard(
          item: cobdObraCatalogo(musico: 'Banda del Galeras'))));
      expect(find.text('Banda del Galeras'), findsOneWidget);
      // cobdObra llega el 1 de enero de 2025
      expect(find.text('1 de enero de 2025'), findsOneWidget);
      expect(find.text('Canción del Galeras'), findsOneWidget);
      expect(find.text('B'), findsOneWidget, reason: 'sin foto, la inicial');
      await tester.tap(find.bySemanticsLabel('Ver el perfil de Banda del Galeras'));
      await tester.pumpAndSettle();
      expect(find.text('ruta: /musicians/banda-del-galeras'), findsOneWidget);
    });

    testWidgets('con foto del músico la usa en el avatar; sin nombre, una nota',
        (tester) async {
      await tester.pumpWidget(caja(ObraMusicalCatalogoCard(
          item: cobdObraCatalogo(musico: '', foto: 'https://img.test/m.jpg'))));
      final avatar = tester.widget<CircleAvatar>(find.byType(CircleAvatar));
      expect(avatar.foregroundImage, isA<CachedNetworkImageProvider>());
      expect((avatar.foregroundImage! as CachedNetworkImageProvider).url,
          'https://img.test/m.jpg');
      expect(find.text('♪'), findsOneWidget);
    });

    testWidgets('abrir un enlace de la obra lo abre y cuenta la vista de esa obra',
        (tester) async {
      final repo = CobdRepoMusicos();
      final canales = CobdCanales(tester)..instalar();
      await tester.pumpWidget(covbApp(
        Scaffold(
          body: ObraMusicalCatalogoCard(
            item: ObraMusicalCatalogo(
              obra: cobdObra(id: 'w7', youtube: 'https://youtu.be/galeras'),
              musicianName: 'Banda del Galeras',
              musicianSlug: 'banda-del-galeras',
            ),
          ),
        ),
        overrides: [
          musicianRepositoryProvider.overrideWithValue(repo),
          currentUserIdProvider.overrideWith((ref) async => 'u-1'),
        ],
      ));
      await tester.pumpAndSettle();
      expect(repo.vistas, isEmpty, reason: 'solo mirar la tarjeta no cuenta');

      await tester.tap(find.text('YouTube'));
      await tester.pumpAndSettle();

      expect(canales.abiertos, ['https://youtu.be/galeras']);
      expect(repo.vistas, ['w7']);
    });
  });

  group('CatalogoTipoSelector', () {
    testWidgets('cambia de pestaña y avisa; tocar la que ya está no hace nada',
        (tester) async {
      var cambios = 0;
      late WidgetRef ref;
      await tester.pumpWidget(ProviderScope(
        child: MaterialApp(
          home: Scaffold(
            body: Consumer(builder: (_, r, __) {
              ref = r;
              return CatalogoTipoSelector(onCambio: () => cambios++);
            }),
          ),
        ),
      ));
      await tester.tap(find.text('Obras de arte'));
      expect(cambios, 0);
      expect(ref.read(catalogoEnMusicaProvider), isFalse);

      await tester.tap(find.text('Obras musicales'));
      await tester.pump();
      expect(cambios, 1);
      expect(ref.read(catalogoEnMusicaProvider), isTrue);

      await tester.tap(find.text('Obras musicales'));
      expect(cambios, 1);
      await tester.tap(find.text('Obras de arte'));
      await tester.pump();
      expect(cambios, 2);
      expect(ref.read(catalogoEnMusicaProvider), isFalse);
    });
  });

  group('AnadirObraSheet', () {
    late CobdRepoMusicos repo;

    Future<void> abrirHoja(WidgetTester tester) async {
      await tester.pumpWidget(covbApp(
        Scaffold(
          body: Builder(
            builder: (context) => TextButton(
              onPressed: () => showModalBottomSheet(
                  context: context, builder: (_) => const AnadirObraSheet()),
              child: const Text('abrir'),
            ),
          ),
        ),
        overrides: [musicianRepositoryProvider.overrideWithValue(repo)],
      ));
      await tester.tap(find.text('abrir'));
      await tester.pumpAndSettle();
    }

    setUp(() => repo = CobdRepoMusicos());

    testWidgets('«Obra de arte» cierra la hoja y abre el formulario de obras',
        (tester) async {
      await abrirHoja(tester);
      expect(find.text('¿Qué quieres añadir?'), findsOneWidget);
      await tester.tap(find.text('Obra de arte'));
      await tester.pumpAndSettle();
      expect(find.text('ruta: /artworks/publish'), findsOneWidget);
      expect(find.text('¿Qué quieres añadir?'), findsNothing);
    });

    testWidgets('con perfil de músico, «Obra musical» abre el formulario de la obra',
        (tester) async {
      repo.miPerfil = cobdMusico(slug: 'yo');
      await abrirHoja(tester);
      expect(find.text('Canción, video, presentación en vivo o podcast'),
          findsOneWidget);
      await tester.tap(find.text('Obra musical'));
      await tester.pumpAndSettle();
      expect(find.text('ruta: /musicians/works/publish'), findsOneWidget);
    });

    testWidgets('sin perfil de músico, «Obra musical» lleva primero a crearlo',
        (tester) async {
      await abrirHoja(tester);
      expect(
          find.text('Primero crea tu perfil de músico; después añades la obra.'),
          findsOneWidget);
      await tester.tap(find.text('Obra musical'));
      await tester.pumpAndSettle();
      expect(find.text('ruta: /artistic-profile'), findsOneWidget);
    });

    testWidgets('mientras revisa el perfil, la opción musical no se puede tocar',
        (tester) async {
      final puerta = Completer<void>();
      repo.puertaMiPerfil = puerta.future;
      await tester.pumpWidget(const SizedBox());
      await tester.pumpWidget(covbApp(
        Scaffold(
          body: Builder(
            builder: (context) => TextButton(
              onPressed: () => showModalBottomSheet(
                  context: context, builder: (_) => const AnadirObraSheet()),
              child: const Text('abrir'),
            ),
          ),
        ),
        overrides: [musicianRepositoryProvider.overrideWithValue(repo)],
      ));
      await tester.tap(find.text('abrir'));
      await tester.pump(const Duration(milliseconds: 400));
      expect(find.text('Revisando tu perfil de músico…'), findsOneWidget);
      final tile = tester.widget<ListTile>(
          find.widgetWithText(ListTile, 'Obra musical'));
      expect(tile.enabled, isFalse);
      puerta.complete();
      await tester.pumpAndSettle();
    });

    testWidgets('si no se pudo revisar el perfil, tocar reintenta', (tester) async {
      repo.errorMiPerfil = 'Sin red';
      await abrirHoja(tester);
      expect(
          find.text('No pudimos revisar tu perfil de músico. Toca para reintentar.'),
          findsOneWidget);
      repo
        ..errorMiPerfil = null
        ..miPerfil = cobdMusico(slug: 'yo');
      await tester.tap(find.text('Obra musical'));
      await tester.pumpAndSettle();
      expect(find.text('Canción, video, presentación en vivo o podcast'),
          findsOneWidget);
      expect(find.text('¿Qué quieres añadir?'), findsOneWidget,
          reason: 'reintentar no cierra la hoja');
    });
  });
}
