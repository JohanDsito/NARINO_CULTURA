// Favoritos con estado fijo y toques registrados (sin red).
import 'package:narino_cultura/features/marketplace/data/marketplace_repository.dart';
import 'package:narino_cultura/features/marketplace/domain/favorite_model.dart';
import 'package:narino_cultura/features/marketplace/domain/marketplace_state.dart';
import 'package:narino_cultura/features/marketplace/presentation/providers/favorites_provider.dart';

class CovbFavoritesNotifier extends FavoritesNotifier {
  CovbFavoritesNotifier({
    FavoritesState inicial = const FavoritesState(),
  }) : super(MarketplaceRepository()) {
    state = inicial;
  }

  final alternados = <String>[];
  int cargas = 0;

  @override
  Future<void> loadFavorites() async {
    cargas++;
  }

  @override
  Future<void> toggleFavorite(String obraId, {FavoriteModel? favorito}) async {
    alternados.add(obraId);
    final pasa = !state.isFavorite(obraId);
    state = state.copyWith(pending: {obraId: pasa});
  }
}
