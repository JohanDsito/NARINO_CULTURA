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

import '../../../support/cobd_harness.dart';
import '../../../support/cobd_musicos.dart';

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
    expect(find.text('2 artistas'), findsOneWidget);
    expect(find.text('Los Andinos'), findsOneWidget);
    expect(find.text('Marimba Viva'), findsOneWidget);
    expect(find.text('Descubre tu sonido'), findsOneWidget);
  });

  testWidgets('con un solo músico dice "1 artista"', (tester) async {
    repo.musicos = [cobdMusico()];
    await abrir(tester);
    expect(find.text('1 artista'), findsOneWidget);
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

  testWidgets('los chips de género filtran y se quitan al repetir',
      (tester) async {
    await abrir(tester);
    expect(find.text('Todos'), findsOneWidget);

    await tester.tap(find.text('Rock'));
    await tester.pumpAndSettle();
    expect(repo.consultas.last['genre'], 'rock');

    await tester.tap(find.text('Rock'));
    await tester.pumpAndSettle();
    expect(repo.consultas.last['genre'], isNull);

    await tester.tap(find.text('Salsa'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Todos'));
    await tester.pumpAndSettle();
    expect(repo.consultas.last['genre'], isNull);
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

  testWidgets('V-0032: seguir en el detalle y volver: la lista ya dice «Siguiendo», sin recargar', (tester) async {
    cobdPantalla(tester, alto: 2000);
    await tester.pumpWidget(cobdApp(
      const MusiciansScreen(),
      rutas: [GoRoute(path: '/musicians/:slug', builder: (_, s) => MusicianDetailScreen(slug: s.pathParameters['slug']!))],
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

  testWidgets('V-0032: el estado sale de cada músico, sin depender de la lista aparte de seguidos', (tester) async {
    // El servidor dice en el músico que lo sigue; la lista de seguidos (vacía aquí) ya no se consulta
    repo.musicos = [cobdMusico(slug: 'a', name: 'Los Andinos', isFollowing: true), cobdMusico(slug: 'b', name: 'Marimba Viva')];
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
    expect(find.text('No se pudo actualizar. Intenta de nuevo.'),
        findsOneWidget);
  });
}
