import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:narino_cultura/features/marketplace/data/marketplace_repository.dart';
import 'package:narino_cultura/features/marketplace/domain/favorite_model.dart';
import 'package:narino_cultura/features/marketplace/presentation/providers/cart_provider.dart';
import 'package:narino_cultura/features/marketplace/presentation/providers/favorites_provider.dart';
import 'package:narino_cultura/features/marketplace/presentation/screens/favorites_screen.dart';

import '../support/mkt_factories.dart';
import '../support/mkt_install_fake_path_provider.dart';
import '../support/mkt_pump_app.dart';

class _MockRepo extends Mock implements MarketplaceRepository {}

void main() {
  late _MockRepo repo;

  setUp(() {
    repo = _MockRepo();
    when(() => repo.removeFavorite(any())).thenAnswer((_) async {});
    when(() => repo.addFavorite(any())).thenAnswer((_) async {});
  });

  Future<void> abrir(WidgetTester tester, List<FavoriteModel> favs) {
    when(() => repo.getFavorites()).thenAnswer((_) async => favs);
    return mktPumpApp(
      tester,
      FavoritesScreen(key: UniqueKey()),
      overrides: [marketplaceRepositoryProvider.overrideWithValue(repo)],
    );
  }

  group('pantalla', () {
    testWidgets('lista las obras guardadas con precio, artista y cuántas son',
        (tester) async {
      await abrir(tester, [
        mktFavorite(id: 'f1', obraId: 'o1', titulo: 'Cóndor Andino'),
        mktFavorite(
            id: 'f2',
            obraId: 'o2',
            titulo: 'Sin precio',
            artista: '',
            precio: null),
      ]);

      expect(find.text('Favoritos · 2'), findsOneWidget);
      expect(find.text('Cóndor Andino'), findsOneWidget);
      expect(find.text('María Torres'), findsOneWidget);
      expect(find.text(r'$320.000'), findsOneWidget);
      expect(find.text('En exhibición'), findsOneWidget);
    });

    testWidgets('una obra con precio 0 también figura en exhibición',
        (tester) async {
      await abrir(tester, [mktFavorite(precio: 0)]);
      expect(find.text('En exhibición'), findsOneWidget);
    });

    testWidgets('marca las obras vendidas y las que están en subasta',
        (tester) async {
      await abrir(tester, [
        mktFavorite(id: 'f1', obraId: 'o1', titulo: 'Vendida', estado: 'vendida'),
        mktFavorite(
            id: 'f2', obraId: 'o2', titulo: 'Subastada', estado: 'en_subasta'),
        mktFavorite(id: 'f3', obraId: 'o3', titulo: 'Libre'),
      ]);

      expect(find.text('Vendida'), findsNWidgets(2)); // título + insignia
      expect(find.text('En subasta'), findsOneWidget);
    });

    testWidgets('tocar la tarjeta abre la obra', (tester) async {
      await abrir(tester, [mktFavorite(obraId: 'obra-3')]);

      await tester.tap(find.text('Cóndor Andino'));
      await mktSettle(tester);

      expect(find.text('ruta:/artworks/obra-3'), findsOneWidget);
    });

    testWidgets('con foto la pide y, si no llega, deja el respaldo',
        (tester) async {
      installMktFakePathProvider();
      await abrir(tester, [
        const FavoriteModel(
          id: 'f1',
          obraId: 'o1',
          obraTitulo: 'Con foto',
          artistaNombre: 'María',
          estado: 'disponible',
          imagenUrl: 'https://img.test/a.png',
        ),
      ]);

      expect(find.text('Con foto'), findsOneWidget);
      await esperarFalloDeImagenesMkt(tester);
      expect(find.byIcon(Icons.palette_outlined), findsOneWidget);
    });

    testWidgets('mientras carga muestra un indicador', (tester) async {
      final gate = Completer<List<FavoriteModel>>();
      when(() => repo.getFavorites()).thenAnswer((_) => gate.future);
      await mktPumpApp(tester, const FavoritesScreen(),
          overrides: [marketplaceRepositoryProvider.overrideWithValue(repo)]);

      expect(find.byType(CircularProgressIndicator), findsOneWidget);
      gate.complete([]);
      await mktSettle(tester);
    });

    testWidgets('sin favoritos "Explorar el catálogo" lleva al catálogo',
        (tester) async {
      await abrir(tester, const []);

      await tester.tap(find.text('Explorar el catálogo'));
      await mktSettle(tester);

      expect(find.text('ruta:/catalog'), findsOneWidget);
    });

    testWidgets('deslizar hacia abajo recarga la lista', (tester) async {
      await abrir(tester, [mktFavorite()]);

      await tester.fling(find.byType(GridView), const Offset(0, 400), 1000);
      await mktSettle(tester);
      await tester.pump(const Duration(seconds: 1));

      verify(() => repo.getFavorites()).called(2);
    });
  });

  group('quitar un favorito', () {
    testWidgets('quitar muestra el aviso con "Deshacer" que lo vuelve a poner',
        (tester) async {
      await abrir(tester, [mktFavorite(obraId: 'o1')]);

      // El corazón tiene su etiqueta semántica "Quitar de favoritos".
      await tester.tap(find.byIcon(Icons.favorite_rounded));
      await mktSettle(tester);

      verify(() => repo.removeFavorite('o1')).called(1);
      expect(find.text('Quitaste "Cóndor Andino" de favoritos.'),
          findsOneWidget);
      expect(find.text('Aún no guardas favoritos'), findsOneWidget);

      await tester.tap(find.text('Deshacer'));
      await mktSettle(tester);

      verify(() => repo.addFavorite('o1')).called(1);
      expect(find.text('Favoritos · 1'), findsOneWidget);
    });

    testWidgets(
        'MO-EXP-01: "Deshacer" funciona aunque ya se haya salido de Favoritos',
        (tester) async {
      when(() => repo.getFavorites())
          .thenAnswer((_) async => [mktFavorite(obraId: 'o1')]);
      await mktPumpApp(
        tester,
        FavoritesScreen(key: UniqueKey()),
        pushed: true,
        overrides: [marketplaceRepositoryProvider.overrideWithValue(repo)],
      );
      await tester.tap(find.byIcon(Icons.favorite_rounded));
      await mktSettle(tester);

      // Se sale de Favoritos: la pantalla se cierra, el aviso sigue a la vista
      await tester.tap(find.byType(BackButton));
      await mktSettle(tester);
      await tester.pump(const Duration(seconds: 1)); // la transición de salida
      expect(find.byType(FavoritesScreen), findsNothing);
      expect(find.text('Deshacer'), findsOneWidget);

      await tester.tap(find.text('Deshacer'));
      await mktSettle(tester);
      expect(tester.takeException(), isNull);
      verify(() => repo.addFavorite('o1')).called(1);
    });

    testWidgets('si el servidor falla la obra vuelve y no hay aviso de quitada',
        (tester) async {
      when(() => repo.removeFavorite('o1')).thenThrow('Sin conexión');
      await abrir(tester, [mktFavorite(obraId: 'o1')]);

      await tester.tap(find.byIcon(Icons.favorite_rounded));
      await mktSettle(tester);

      expect(find.text('Cóndor Andino'), findsOneWidget);
      expect(find.textContaining('Quitaste'), findsNothing);
    });
  });

  group('FavoritesNotifier: caminos que faltaban', () {
    late FavoritesNotifier notifier;
    setUp(() => notifier = FavoritesNotifier(repo));

    test('quitar una obra la saca de la lista y deja de ser favorita',
        () async {
      when(() => repo.getFavorites()).thenAnswer(
          (_) async => [mktFavorite(obraId: 'o1'), mktFavorite(id: 'f2', obraId: 'o2')]);
      await notifier.loadFavorites();

      await notifier.toggleFavorite('o1');

      verify(() => repo.removeFavorite('o1')).called(1);
      expect(notifier.state.favorites.map((f) => f.obraId), ['o2']);
      expect(notifier.state.isFavorite('o1'), isFalse);
      expect(notifier.state.pending, isEmpty);
    });

    test('si falla quitar avisa "No se pudo quitar de favoritos"', () async {
      when(() => repo.getFavorites())
          .thenAnswer((_) async => [mktFavorite(obraId: 'o1')]);
      await notifier.loadFavorites();
      when(() => repo.removeFavorite('o1')).thenThrow('Sin conexión');

      await notifier.toggleFavorite('o1');

      expect(notifier.state.actionError,
          'No se pudo quitar de favoritos. Sin conexión');
      expect(notifier.state.isFavorite('o1'), isTrue);

      notifier.clearActionError();
      expect(notifier.state.actionError, isNull);
    });

    test('sin datos de la obra, al agregar recarga la lista del servidor',
        () async {
      when(() => repo.getFavorites()).thenAnswer((_) async => []);
      await notifier.loadFavorites();
      when(() => repo.getFavorites())
          .thenAnswer((_) async => [mktFavorite(obraId: 'o5')]);

      await notifier.toggleFavorite('o5');

      expect(notifier.state.favorites.single.obraId, 'o5');
    });

    test('el primer toque, con la lista sin cargar, la carga antes de decidir',
        () async {
      when(() => repo.getFavorites())
          .thenAnswer((_) async => [mktFavorite(obraId: 'o1')]);

      // La obra ya era favorita en el servidor: el toque la quita.
      await notifier.toggleFavorite('o1');

      verify(() => repo.getFavorites()).called(1);
      verify(() => repo.removeFavorite('o1')).called(1);
      verifyNever(() => repo.addFavorite(any()));
    });

    // Regresión: loadFavorites (igual que loadCart y loadOrders) leía `state`
    // antes del await y al terminar pisaba la marca "pendiente" de otro toque,
    // así que la petición salía dos veces.
    test('un segundo toque que llega mientras se carga la lista se ignora',
        () async {
      final cargaLista = Completer<void>();
      final respuestaAgregar = Completer<void>();
      when(() => repo.getFavorites()).thenAnswer((_) async {
        await cargaLista.future;
        return [];
      });
      when(() => repo.addFavorite('o9'))
          .thenAnswer((_) => respuestaAgregar.future);

      final primero = notifier.toggleFavorite('o9');
      final segundo = notifier.toggleFavorite('o9');
      cargaLista.complete();
      await primero;
      respuestaAgregar.complete();
      await segundo;

      verify(() => repo.addFavorite('o9')).called(1);
    });
  });
}
