import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:narino_cultura/features/artists/data/artist_directory_repository.dart';
import 'package:narino_cultura/features/artists/presentation/providers/artist_directory_provider.dart';
import 'package:narino_cultura/features/artists/presentation/screens/artists_screen.dart';
import 'package:narino_cultura/features/profile/domain/profile_model.dart';

import '../../support/cobd_harness.dart';

ProfileModel _perfil(int i) => ProfileModel.fromJson({
      'slug': 'artista-$i',
      'artistic_name': 'Artista $i',
      'discipline': 'Pintura',
      'city': 'Pasto',
    });

/// Respuestas en cola; cada llamada toma la siguiente (un Object es un error).
class _Repo extends ArtistDirectoryRepository {
  final List<({String? search, int page})> llamadas = [];
  final List<Object> respuestas = [];
  Completer<void>? puerta;

  @override
  Future<ArtistPage> getArtists({String? search, int page = 1}) async {
    llamadas.add((search: search, page: page));
    if (puerta != null) await puerta!.future;
    final r = respuestas.removeAt(0);
    if (r is ArtistPage) return r;
    throw r;
  }
}

ArtistPage _pagina(int desde, int cuantos, {int total = 30, bool hasMore = false}) =>
    (
      artists: [for (var i = desde; i < desde + cuantos; i++) _perfil(i)],
      total: total,
      hasMore: hasMore,
    );

void main() {
  late _Repo repo;

  setUp(() => repo = _Repo());

  Future<void> abrir(WidgetTester tester) async {
    cobdPantalla(tester, alto: 900);
    await tester.pumpWidget(cobdApp(
      const ArtistsScreen(),
      destinos: ['/artistas/:slug', '/catalog'],
      overrides: [artistDirectoryRepositoryProvider.overrideWithValue(repo)],
    ));
    await tester.pump();
    await tester.pump();
  }

  testWidgets('lista los artistas con su total y abre su perfil', (tester) async {
    repo.respuestas.add(_pagina(1, 3, total: 3));
    await abrir(tester);

    // El título del encabezado; «Artistas» también es la pestaña interna (V-0033)
    expect(find.descendant(of: find.byType(AppBar), matching: find.text('Artistas')), findsOneWidget);
    expect(find.descendant(of: find.byType(TabBar), matching: find.text('Músicos')), findsOneWidget);
    expect(find.text('3 artistas'), findsOneWidget);
    expect(find.text('Artista 1'), findsOneWidget);
    expect(find.text('Artista 3'), findsOneWidget);

    await tester.tap(find.text('Artista 2'));
    await cobdAsentar(tester);
    expect(find.text('DESTINO /artistas/artista-2'), findsOneWidget);
  });

  testWidgets('con un solo artista dice "1 artista"', (tester) async {
    repo.respuestas.add(_pagina(1, 1, total: 1));
    await abrir(tester);
    expect(find.text('1 artista'), findsOneWidget);
  });

  testWidgets('mientras carga muestra un indicador', (tester) async {
    repo.puerta = Completer<void>();
    repo.respuestas.add(_pagina(1, 1, total: 1));
    await abrir(tester);
    expect(find.byType(CircularProgressIndicator), findsOneWidget);
    repo.puerta!.complete();
    await tester.pump();
    await tester.pump();
    expect(find.byType(CircularProgressIndicator), findsNothing);
  });

  testWidgets('busca al dejar de escribir y el texto llega al servidor',
      (tester) async {
    repo.respuestas
      ..add(_pagina(1, 3, total: 3))
      ..add(_pagina(7, 1, total: 1));
    await abrir(tester);
    // RF44: el buscador también encuentra por oficio
    expect(find.text('Buscar por nombre, disciplina, ciudad u oficio…'), findsOneWidget);

    await tester.enterText(find.byType(TextField), '  ana ');
    await tester.pump(const Duration(milliseconds: 200));
    expect(repo.llamadas, hasLength(1));
    await tester.pump(const Duration(milliseconds: 300));
    await tester.pump();
    await tester.pump();

    expect(repo.llamadas.last, (search: 'ana', page: 1));
    expect(find.text('Artista 7'), findsOneWidget);
    expect(find.text('Artista 1'), findsNothing);
  });

  testWidgets('borrar la búsqueda vuelve a listar todos', (tester) async {
    repo.respuestas
      ..add(_pagina(1, 3, total: 3))
      ..add(_pagina(7, 1, total: 1))
      ..add(_pagina(1, 3, total: 3));
    await abrir(tester);
    await tester.enterText(find.byType(TextField), 'ana');
    await tester.pump(const Duration(milliseconds: 500));
    await tester.pump();
    await tester.pump();

    await tester.tap(find.byTooltip('Borrar búsqueda'));
    await tester.pump();
    await tester.pump();
    await tester.pump();

    expect(repo.llamadas.last, (search: null, page: 1));
    expect(find.text('Artista 1'), findsOneWidget);
    expect(find.byTooltip('Borrar búsqueda'), findsNothing);
  });

  testWidgets('sin resultados ofrece ver todos; sin búsqueda no', (tester) async {
    repo.respuestas
      ..add(_pagina(1, 0, total: 0))
      ..add(_pagina(1, 0, total: 0))
      ..add(_pagina(1, 2, total: 2));
    await abrir(tester);
    expect(find.text('No encontramos artistas'), findsOneWidget);
    expect(find.text('Ver todos'), findsNothing);

    await tester.enterText(find.byType(TextField), 'zzz');
    await tester.pump(const Duration(milliseconds: 500));
    await tester.pump();
    await tester.pump();
    expect(find.text('Ver todos'), findsOneWidget);

    await tester.tap(find.text('Ver todos'));
    await tester.pump();
    await tester.pump();
    await tester.pump();
    expect(find.text('Artista 2'), findsOneWidget);
  });

  testWidgets('si falla la carga muestra el motivo y permite reintentar',
      (tester) async {
    repo.respuestas
      ..add('Sin conexión con el servidor.')
      ..add(_pagina(1, 2, total: 2));
    await abrir(tester);
    expect(find.text('No pudimos cargar los artistas'), findsOneWidget);
    expect(find.text('Sin conexión con el servidor.'), findsOneWidget);

    await tester.tap(find.text('Reintentar'));
    await tester.pump();
    await tester.pump();
    await tester.pump();
    expect(find.text('Artista 1'), findsOneWidget);
  });

  testWidgets('al llegar al final pide la página siguiente y la agrega',
      (tester) async {
    repo.respuestas
      ..add(_pagina(1, 20, total: 25, hasMore: true))
      ..add(_pagina(21, 5, total: 25));
    await abrir(tester);
    expect(repo.llamadas, hasLength(1));

    await tester.drag(find.byType(ListView), const Offset(0, -3000));
    await tester.pump();
    await tester.pump();
    await tester.pump();

    expect(repo.llamadas.last, (search: null, page: 2));
    await tester.drag(find.byType(ListView), const Offset(0, -3000));
    await tester.pump();
    expect(find.text('Artista 25'), findsOneWidget);
  });

  testWidgets('mientras llega la página siguiente muestra un indicador al final',
      (tester) async {
    repo.respuestas
      ..add(_pagina(1, 20, total: 25, hasMore: true))
      ..add(_pagina(21, 5, total: 25));
    await abrir(tester);

    repo.puerta = Completer<void>();
    await tester.drag(find.byType(ListView), const Offset(0, -3000));
    await tester.pump();
    await tester.pump();
    expect(find.byType(CircularProgressIndicator), findsOneWidget);
    repo.puerta!.complete();
    await tester.pump();
    await tester.pump();
  });

  testWidgets('si falla la página siguiente muestra reintentar al final',
      (tester) async {
    repo.respuestas
      ..add(_pagina(1, 20, total: 25, hasMore: true))
      ..add('Sin conexión.')
      ..add(_pagina(21, 5, total: 25));
    await abrir(tester);

    await tester.drag(find.byType(ListView), const Offset(0, -3000));
    await tester.pump();
    await tester.pump();
    await tester.pump();
    final reintentar = find.textContaining('Sin conexión. Reintentar');
    expect(reintentar, findsOneWidget);

    // Seguir en el final de la lista no reintenta solo.
    await tester.drag(find.byType(ListView), const Offset(0, -300));
    await tester.pump();
    await tester.pump();
    expect(repo.llamadas, hasLength(2));

    await tester.tap(reintentar);
    await tester.pump();
    await tester.pump();
    await tester.pump();
    expect(repo.llamadas.last, (search: null, page: 2));
    expect(find.textContaining('Reintentar'), findsNothing);
  });

  testWidgets('el gesto de volver sin historial lleva al catálogo',
      (tester) async {
    repo.respuestas.add(_pagina(1, 1, total: 1));
    await abrir(tester);
    await tester.state<NavigatorState>(find.byType(Navigator).first).maybePop();
    await cobdAsentar(tester);
    expect(find.text('DESTINO /catalog'), findsOneWidget);
  });

  testWidgets('el gesto de volver con historial regresa a la pantalla anterior',
      (tester) async {
    repo.respuestas.add(_pagina(1, 1, total: 1));
    cobdPantalla(tester, alto: 900);
    final router = GoRouter(initialLocation: '/inicio', routes: [
      GoRoute(
          path: '/inicio',
          builder: (_, __) => const Scaffold(body: Text('PANTALLA inicio'))),
      GoRoute(path: '/artists', builder: (_, __) => const ArtistsScreen()),
    ]);
    addTearDown(router.dispose);
    await tester.pumpWidget(ProviderScope(
      overrides: [artistDirectoryRepositoryProvider.overrideWithValue(repo)],
      child: MaterialApp.router(routerConfig: router),
    ));
    router.push('/artists');
    await tester.pumpAndSettle();
    expect(find.byType(ArtistsScreen), findsOneWidget);

    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.text('PANTALLA inicio'), findsOneWidget);
  });
}
