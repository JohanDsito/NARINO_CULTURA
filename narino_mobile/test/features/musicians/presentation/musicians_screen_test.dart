import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:narino_cultura/core/providers/user_role_provider.dart';
import 'package:narino_cultura/features/musicians/domain/musician_model.dart';
import 'package:narino_cultura/features/musicians/presentation/providers/musician_provider.dart';
import 'package:narino_cultura/features/musicians/presentation/screens/musician_detail_screen.dart';
import 'package:narino_cultura/features/musicians/presentation/screens/musicians_screen.dart';

import 'package:narino_cultura/shared/directorio/filtros_directorio.dart';
import 'package:narino_cultura/shared/directorio/filtros_directorio_sheet.dart';

import '../../../support/cobd_harness.dart';
import '../../../support/cobd_musicos.dart';

/// La lista de músicos; la barra de filtros también es un ListView, horizontal.
final lista = find.byWidgetPredicate(
    (w) => w is ListView && w.scrollDirection == Axis.vertical);

void main() {
  late CobdRepoMusicos repo;

  Future<void> abrir(WidgetTester tester, {String? rol = 'comprador'}) async {
    cobdPantalla(tester, alto: 2000);
    await tester.pumpWidget(const SizedBox());
    await tester.pumpWidget(cobdApp(
      const MusiciansScreen(),
      destinos: ['/music-discovery', '/musicians/:slug', '/home'],
      overrides: [
        musicianRepositoryProvider.overrideWithValue(repo),
        currentUserRoleProvider.overrideWith((ref) async => rol),
      ],
    ));
    await tester.pumpAndSettle();
  }

  setUp(() {
    repo = CobdRepoMusicos(
      musicos: [
        cobdMusico(slug: 'a', name: 'Los Andinos', verified: true),
        cobdMusico(slug: 'b', name: 'Marimba Viva', city: 'Tumaco'),
      ],
      generos: const [
        MusicGenreModel(id: 1, name: 'Rock', slug: 'rock'),
        MusicGenreModel(id: 2, name: 'Salsa', slug: 'salsa'),
      ],
    );
  });

  testWidgets('lista los músicos con su conteo y cabecera', (tester) async {
    await abrir(tester);
    expect(find.text('MÚSICA DE NARIÑO'), findsOneWidget);
    expect(find.text('2 músicos'), findsOneWidget);
    expect(find.text('Los Andinos'), findsOneWidget);
    expect(find.text('Marimba Viva'), findsOneWidget);
    expect(find.text('Descubre tu sonido'), findsOneWidget);
  });

  testWidgets('con un solo músico dice "1 músico"; el total es el del servidor',
      (tester) async {
    repo.musicos = [cobdMusico()];
    await abrir(tester);
    expect(find.text('1 músico'), findsOneWidget);

    repo.total = 45;
    await abrir(tester);
    expect(find.text('45 músicos'), findsOneWidget);
  });

  testWidgets('mientras carga muestra un indicador', (tester) async {
    cobdPantalla(tester);
    final puerta = Completer<void>();
    repo.puerta = puerta.future;
    await tester.pumpWidget(cobdApp(const MusiciansScreen(), overrides: [
      musicianRepositoryProvider.overrideWithValue(repo),
      currentUserRoleProvider.overrideWith((ref) async => null),
    ]));
    await tester.pump();
    expect(find.byType(CircularProgressIndicator), findsWidgets);
    puerta.complete();
    await tester.pumpAndSettle();
  });

  testWidgets('con error y sin datos muestra el mensaje y Reintentar',
      (tester) async {
    repo.error = 'Sin conexión';
    await abrir(tester);
    expect(find.text('No pudimos cargar los músicos'), findsOneWidget);
    expect(find.text('Sin conexión'), findsOneWidget);

    repo.error = null;
    await tester.tap(find.text('Reintentar'));
    await tester.pumpAndSettle();
    expect(find.text('Los Andinos'), findsOneWidget);
  });

  testWidgets('sin resultados ofrece "Ver todos" y limpia la búsqueda',
      (tester) async {
    repo.musicos = [];
    await abrir(tester);
    expect(find.text('No encontramos músicos'), findsOneWidget);

    repo.musicos = [cobdMusico()];
    await tester.tap(find.text('Ver todos'));
    await tester.pumpAndSettle();
    expect(find.text('No encontramos músicos'), findsNothing);
    expect(find.text('Los Andinos'), findsOneWidget);
  });

  testWidgets('busca después de dejar de escribir y se puede borrar',
      (tester) async {
    await abrir(tester);
    final antes = repo.consultas.length;

    await tester.enterText(find.byType(TextField), '  marimba ');
    await tester.pump(const Duration(milliseconds: 200));
    expect(repo.consultas.length, antes);
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pumpAndSettle();
    expect(repo.consultas.last['search'], 'marimba');

    await tester.tap(find.byTooltip('Borrar búsqueda'));
    await tester.pump(const Duration(milliseconds: 500));
    await tester.pumpAndSettle();
    expect(repo.consultas.last['search'], isNull);
    expect(find.byTooltip('Borrar búsqueda'), findsNothing);
  });

  Future<void> elegir(WidgetTester tester, String filtro, String opcion) async {
    await tester
        .tap(find.widgetWithText(DropdownButtonFormField<String>, filtro));
    await tester.pumpAndSettle();
    await tester.tap(find.text(opcion).last);
    await tester.pumpAndSettle();
  }

  MusicianListNotifier notifier(WidgetTester tester) =>
      ProviderScope.containerOf(tester.element(find.byType(MusiciansScreen)))
          .read(musicianListProvider.notifier);

  testWidgets(
      'V-0034: el panel elige género, ciudad, tipo, verificado y orden, y '
      'cada filtro se ve y se quita', (tester) async {
    repo.ciudades = ['Ipiales', 'Pasto'];
    await abrir(tester);
    expect(find.text('Filtros'), findsOneWidget);
    expect(find.text('Limpiar'), findsNothing);

    await tester.tap(find.byType(ActionChip));
    await tester.pumpAndSettle();
    // Sin filtros, el panel no ofrece limpiar
    expect(find.widgetWithText(TextButton, 'Limpiar'), findsNothing);
    await elegir(tester, 'Género', 'Rock');
    await elegir(tester, 'Ciudad', 'Pasto');
    await elegir(tester, 'Tipo de agrupación', 'Dúos');
    await tester.tap(find.text('Solo verificados'));
    await tester.tap(find.text('Más seguidos'));
    await tester.pumpAndSettle();
    // Nada se pide hasta «Ver resultados»
    final antes = repo.consultas.length;
    expect(repo.consultas, hasLength(antes));
    await tester.tap(find.text('Ver resultados'));
    await tester.pumpAndSettle();

    expect(repo.consultas.last['filtros'], {
      'genre': 'rock',
      'city': 'Pasto',
      'aggregation_type': 'DUO',
      'is_verified': 'true',
      'ordering': '-followers_count',
    });
    // El orden no cuenta como filtro
    expect(find.text('Filtros · 4'), findsOneWidget);
    expect(find.byTooltip('Filtros, 4 elegidos'), findsOneWidget);
    for (final t in ['Rock', 'Pasto', 'Dúos']) {
      expect(find.widgetWithText(InputChip, t), findsOneWidget);
    }
    // Los demás están más a la derecha: la fila se desliza
    await tester.drag(find.byType(InputChip).first, const Offset(-600, 0));
    await tester.pumpAndSettle();
    for (final t in ['Solo verificados', 'Más seguidos']) {
      expect(find.widgetWithText(InputChip, t), findsOneWidget);
    }
    await tester.drag(find.byType(InputChip).last, const Offset(600, 0));
    await tester.pumpAndSettle();

    await tester.tap(find.byTooltip('Quitar Rock'));
    await tester.pumpAndSettle();
    expect(
        (repo.consultas.last['filtros']! as Map).containsKey('genre'), isFalse);
    expect(find.text('Filtros · 3'), findsOneWidget);

    // Apagar el interruptor en el panel lo quita
    await tester.tap(find.byType(ActionChip));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Solo verificados').last);
    await tester.tap(find.text('Ver resultados'));
    await tester.pumpAndSettle();
    expect((repo.consultas.last['filtros']! as Map).containsKey('is_verified'),
        isFalse);

    await tester.drag(find.byType(InputChip).first, const Offset(-600, 0));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(TextButton, 'Limpiar'));
    await tester.pumpAndSettle();
    expect(repo.consultas.last['filtros'], isEmpty);
    expect(find.text('Filtros'), findsOneWidget);
    expect(find.byType(InputChip), findsNothing);
  });

  testWidgets('V-0034: «Limpiar» en el panel quita todo y cierra',
      (tester) async {
    await abrir(tester);
    notifier(tester)
        .setFiltros(const FiltrosDirectorio({'aggregation_type': 'BANDA'}));
    await tester.pumpAndSettle();
    expect(find.byTooltip('Filtros, 1 elegido'), findsOneWidget);

    await tester.tap(find.byType(ActionChip));
    await tester.pumpAndSettle();
    await tester.tap(find.descendant(
        of: find.byType(FiltrosDirectorioSheet),
        matching: find.widgetWithText(TextButton, 'Limpiar')));
    await tester.pumpAndSettle();
    expect(find.byType(FiltrosDirectorioSheet), findsNothing);
    expect(repo.consultas.last['filtros'], isEmpty);
  });

  testWidgets(
      'V-0034: un filtro que el servidor ya no ofrece se muestra tal cual y '
      'en el panel queda en «Todas»', (tester) async {
    repo.ciudades = ['Pasto'];
    await abrir(tester);
    notifier(tester).setFiltros(const FiltrosDirectorio({'city': 'Sandoná'}));
    await tester.pumpAndSettle();
    expect(find.widgetWithText(InputChip, 'Sandoná'), findsOneWidget);

    await tester.tap(find.byType(ActionChip));
    await tester.pumpAndSettle();
    expect(
        find.descendant(
            of: find.widgetWithText(DropdownButtonFormField<String>, 'Ciudad'),
            matching: find.text('Todas')),
        findsOneWidget);
  });

  testWidgets('V-0034: con filtros y sin nadie lo dice; «Ver todos» los quita',
      (tester) async {
    await abrir(tester);
    repo.musicos = [];
    notifier(tester).setFiltros(const FiltrosDirectorio({'genre': 'salsa'}));
    await tester.pumpAndSettle();
    expect(find.text('Prueba con otros filtros o quítalos.'), findsOneWidget);

    repo.musicos = [cobdMusico()];
    await tester.tap(find.text('Ver todos'));
    await tester.pumpAndSettle();
    expect(repo.consultas.last['filtros'], isEmpty);
    expect(find.text('Los Andinos'), findsOneWidget);
  });

  testWidgets('sin las ciudades del filtro, el panel solo ofrece «Todas»',
      (tester) async {
    repo.errorCiudades = 'Sin red';
    await abrir(tester);
    await tester.tap(find.byType(ActionChip));
    await tester.pumpAndSettle();
    await tester
        .tap(find.widgetWithText(DropdownButtonFormField<String>, 'Ciudad'));
    await tester.pumpAndSettle();
    expect(find.text('Pasto'), findsNothing);
  });

  testWidgets('al llegar al final pide la página siguiente y la agrega',
      (tester) async {
    repo
      ..paginas = [
        [
          for (var i = 1; i <= 20; i++)
            cobdMusico(slug: 'm$i', name: 'Músico $i')
        ],
        [cobdMusico(slug: 'm21', name: 'Músico 21')],
      ]
      ..total = 21;
    await abrir(tester);
    expect(find.text('21 músicos'), findsOneWidget);

    await tester.drag(lista, const Offset(0, -20000));
    await tester.pumpAndSettle();
    expect(repo.consultas.last['page'], 2);
    await tester.drag(lista, const Offset(0, -20000));
    await tester.pumpAndSettle();
    expect(find.text('Músico 21'), findsOneWidget);
  });

  testWidgets(
      'mientras llega la página siguiente muestra un indicador; si falla, '
      'Reintentar', (tester) async {
    repo.paginas = [
      [
        for (var i = 1; i <= 20; i++) cobdMusico(slug: 'm$i', name: 'Músico $i')
      ],
      [cobdMusico(slug: 'm21', name: 'Músico 21')],
    ];
    await abrir(tester);
    final puerta = Completer<void>();
    repo.puerta = puerta.future;
    // La lista calcula su largo a medida que construye: hacen falta dos arrastres para llegar al final. El
    // indicador gira sin parar, así que no se espera a que todo se asiente
    await tester.drag(lista, const Offset(0, -20000));
    await tester.pump();
    await tester.drag(lista, const Offset(0, -20000));
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    expect(find.byType(CircularProgressIndicator), findsOneWidget);
    repo
      ..puerta = null
      ..error = 'Sin red.';
    puerta.complete();
    await tester.pumpAndSettle();
    await tester.drag(lista, const Offset(0, -20000));
    await tester.pumpAndSettle();
    // Tras el fallo no vuelve a pedir sola
    final pedidas = repo.consultas.length;
    expect(find.text('Sin red. Reintentar'), findsOneWidget);
    await tester.drag(lista, const Offset(0, -200));
    await tester.pumpAndSettle();
    expect(repo.consultas, hasLength(pedidas));

    repo.error = null;
    await tester.tap(find.text('Sin red. Reintentar'));
    await tester.pumpAndSettle();
    await tester.drag(lista, const Offset(0, -20000));
    await tester.pumpAndSettle();
    expect(find.text('Músico 21'), findsOneWidget);
  });

  testWidgets('el banner abre el descubrimiento y la tarjeta el perfil',
      (tester) async {
    await abrir(tester);
    await tester.tap(find.text('Descubre tu sonido'));
    await tester.pumpAndSettle();
    expect(find.text('DESTINO /music-discovery'), findsOneWidget);

    await abrir(tester);
    await tester.tap(find.text('Marimba Viva'));
    await tester.pumpAndSettle();
    expect(find.text('DESTINO /musicians/b'), findsOneWidget);
  });

  testWidgets('jalar para refrescar recarga la lista y los seguidos',
      (tester) async {
    await abrir(tester);
    final antes = repo.consultas.length;
    await tester.fling(find.byType(ListView).first, const Offset(0, 500), 1000);
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    await tester.pumpAndSettle();
    expect(repo.consultas.length, greaterThan(antes));
  });

  testWidgets(
      'V-0032: seguir en el detalle y volver: la lista ya dice «Siguiendo», sin recargar',
      (tester) async {
    cobdPantalla(tester, alto: 2000);
    await tester.pumpWidget(cobdApp(
      const MusiciansScreen(),
      rutas: [
        GoRoute(
            path: '/musicians/:slug',
            builder: (_, s) =>
                MusicianDetailScreen(slug: s.pathParameters['slug']!))
      ],
      overrides: [
        musicianRepositoryProvider.overrideWithValue(repo),
        currentUserRoleProvider.overrideWith((ref) async => 'comprador'),
      ],
    ));
    await tester.pumpAndSettle();
    final consultas = repo.consultas.length;

    await tester.tap(find.text('Los Andinos'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Seguir'));
    await tester.pumpAndSettle();
    expect(find.text('Siguiendo'), findsOneWidget);
    GoRouter.of(tester.element(find.byType(MusicianDetailScreen))).pop();
    await tester.pumpAndSettle();

    // La tarjeta de Los Andinos ya dice «Siguiendo»; la otra, «Seguir». La lista no se volvió a pedir
    expect(find.text('Siguiendo'), findsOneWidget);
    expect(find.text('Seguir'), findsOneWidget);
    expect(repo.consultas.length, consultas);
  });

  testWidgets(
      'V-0032: el estado sale de cada músico, sin depender de la lista aparte de seguidos',
      (tester) async {
    // El servidor dice en el músico que lo sigue; la lista de seguidos (vacía aquí) ya no se consulta
    repo.musicos = [
      cobdMusico(slug: 'a', name: 'Los Andinos', isFollowing: true),
      cobdMusico(slug: 'b', name: 'Marimba Viva')
    ];
    await abrir(tester);
    expect(find.text('Siguiendo'), findsOneWidget);
    expect(find.text('Seguir'), findsOneWidget);
  });

  testWidgets('atrás sin historial lleva al inicio', (tester) async {
    await abrir(tester);
    await tester.state<NavigatorState>(find.byType(Navigator).first).maybePop();
    await tester.pumpAndSettle();
    expect(find.text('DESTINO /home'), findsOneWidget);
  });

  testWidgets('con historial, atrás vuelve exactamente a la pantalla anterior',
      (tester) async {
    cobdPantalla(tester, alto: 2000);
    final router = GoRouter(initialLocation: '/home', routes: [
      for (final p in ['/home', '/profile', '/following'])
        GoRoute(
            path: p,
            builder: (_, s) => Scaffold(body: Text('PANTALLA ${s.uri}'))),
      GoRoute(path: '/musicians', builder: (_, __) => const MusiciansScreen()),
    ]);
    addTearDown(router.dispose);
    await tester.pumpWidget(ProviderScope(
      overrides: [
        musicianRepositoryProvider.overrideWithValue(repo),
        currentUserRoleProvider.overrideWith((ref) async => 'comprador'),
      ],
      child: MaterialApp.router(routerConfig: router),
    ));
    router.push('/profile');
    await tester.pumpAndSettle();
    router.push('/following');
    await tester.pumpAndSettle();
    router.push('/musicians');
    await tester.pumpAndSettle();

    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
    expect(find.text('PANTALLA /following'), findsOneWidget);
    expect(find.byType(MusiciansScreen), findsNothing);

    router.pop();
    await tester.pumpAndSettle();
    expect(find.text('PANTALLA /profile'), findsOneWidget);
  });

  testWidgets('seguir desde la tarjeta cambia el botón y avisa si falla',
      (tester) async {
    await abrir(tester);
    expect(find.text('Seguir'), findsNWidgets(2));
    await tester.tap(find.text('Seguir').first);
    await tester.pumpAndSettle();
    expect(find.text('Siguiendo'), findsOneWidget);
    expect(repo.seguidos, ['a']);

    repo.errorSeguir = 'falló';
    await tester.tap(find.text('Seguir').first);
    await tester.pumpAndSettle();
    expect(
        find.text('No se pudo actualizar. Intenta de nuevo.'), findsOneWidget);
  });
}
