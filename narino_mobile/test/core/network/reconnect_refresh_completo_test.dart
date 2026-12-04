import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:narino_cultura/core/network/api_client.dart';
import 'package:narino_cultura/core/network/reconnect_refresh.dart';
import 'package:narino_cultura/features/artworks/domain/artwork_model.dart';
import 'package:narino_cultura/features/auctions/data/auctions_repository.dart';
import 'package:narino_cultura/features/auctions/domain/auction_model.dart';
import 'package:narino_cultura/features/auctions/presentation/providers/auctions_provider.dart';
import 'package:narino_cultura/features/events/domain/event_model.dart';
import 'package:narino_cultura/features/events/presentation/providers/events_provider.dart';
import 'package:narino_cultura/features/home/presentation/screens/home_screen.dart';
import 'package:narino_cultura/features/home/presentation/screens/home_screen/agenda_section.dart';
import 'package:narino_cultura/features/home/presentation/screens/home_screen/featured_strip.dart';
import 'package:narino_cultura/features/marketplace/data/marketplace_repository.dart';
import 'package:narino_cultura/features/marketplace/domain/favorite_model.dart';
import 'package:narino_cultura/features/marketplace/presentation/providers/cart_provider.dart';
import 'package:narino_cultura/features/marketplace/presentation/providers/favorites_provider.dart';
import 'package:narino_cultura/features/marketplace/presentation/screens/marketplace_screen.dart';

import '../../support/cobd_eventos.dart';

/// Tienda que falla mientras [online] sea false y responde al volver.
class _Tienda extends MarketplaceRepository {
  bool online = false;

  @override
  Future<List<FavoriteModel>> getFavorites() async {
    if (!online) throw 'sin red';
    return const [];
  }
}

class _Subastas extends AuctionsRepository {
  bool online = false;
  int pedidas = 0;

  @override
  Future<List<AuctionModel>> getAuctions({
    String? estado,
    bool mine = false,
    bool participating = false,
  }) async {
    pedidas++;
    if (!online) throw 'sin red';
    return [];
  }
}

void main() {
  late WidgetRef ref;
  late _Tienda tienda;
  late _Subastas subastas;
  late CobdRepoEventos eventos;
  var homeOnline = false;
  var homePedidas = 0;

  setUpAll(() => ApiClient.instance.init());

  setUp(() {
    tienda = _Tienda();
    subastas = _Subastas();
    eventos = CobdRepoEventos(error: 'sin red');
    homeOnline = false;
    homePedidas = 0;
  });

  Future<List<T>> sinRed<T>() async {
    homePedidas++;
    if (!homeOnline) throw 'sin red';
    return <T>[];
  }

  Future<void> montar(WidgetTester tester, {bool abrirTodo = true}) =>
      tester.pumpWidget(ProviderScope(
        overrides: [
          marketplaceRepositoryProvider.overrideWithValue(tienda),
          auctionsRepositoryProvider.overrideWithValue(subastas),
          eventsRepositoryProvider.overrideWithValue(eventos),
          homeFeaturedArtworksProvider
              .overrideWith((r, limit) => sinRed<ArtworkModel>()),
          homeUpcomingEventsProvider
              .overrideWith((r, limit) => sinRed<EventModel>()),
          tiendaObrasProvider.overrideWith((r) => sinRed<ArtworkModel>()),
        ],
        child: MaterialApp(
          home: Consumer(builder: (context, r, _) {
            ref = r;
            if (abrirTodo) {
              r.watch(favoritesProvider);
              r.watch(eventsProvider);
              r.watch(auctionsProvider);
              r.watch(homeFeaturedArtworksProvider(kHomeFeaturedLimit));
              r.watch(homeUpcomingEventsProvider(kHomeAgendaLimit));
              r.watch(tiendaObrasProvider);
            }
            return const SizedBox();
          }),
        ),
      ));

  testWidgets('al volver la red recarga todo lo que quedó en error',
      (tester) async {
    await montar(tester);
    await ref.read(favoritesProvider.notifier).loadFavorites();
    await ref.read(eventsProvider.notifier).loadEvents();
    await ref.read(auctionsProvider.notifier).loadActive();
    await tester.pump();
    expect(ref.read(favoritesProvider).hasError, isTrue);
    expect(ref.read(eventsProvider).hasError, isTrue);
    expect(ref.read(auctionsProvider).hasError, isTrue);

    tienda.online = true;
    subastas.online = true;
    eventos.error = null;
    homeOnline = true;
    final antesHome = homePedidas;

    // favoritos + eventos + subastas + 3 FutureProviders (Inicio x2 y Tienda).
    expect(refreshAfterReconnect(ref), 6);
    await tester.pump();
    await tester.pump();

    expect(ref.read(favoritesProvider).hasError, isFalse);
    expect(ref.read(eventsProvider).hasError, isFalse);
    expect(ref.read(auctionsProvider).hasError, isFalse);
    expect(homePedidas, greaterThan(antesHome));
  });

  testWidgets('no toca lo que nadie ha abierto', (tester) async {
    await montar(tester, abrirTodo: false);
    expect(refreshAfterReconnect(ref), 0);
    expect(subastas.pedidas, 0);
    expect(eventos.consultas, isEmpty);
  });
}
