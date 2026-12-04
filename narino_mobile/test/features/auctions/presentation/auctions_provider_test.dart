import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:narino_cultura/core/network/api_client.dart';
import 'package:narino_cultura/features/artworks/data/artwork_repository.dart';
import 'package:narino_cultura/features/artworks/presentation/providers/artwork_provider.dart';
import 'package:narino_cultura/features/auctions/data/auctions_repository.dart';
import 'package:narino_cultura/features/auctions/presentation/providers/auctions_provider.dart';
import 'package:narino_cultura/features/profile/data/profile_repository.dart';
import 'package:narino_cultura/features/profile/presentation/providers/profile_provider.dart';

import '../support/auc_artwork_factory.dart';
import '../support/auc_fake_profile_notifier.dart';
import '../support/auc_model_factory.dart';
import '../support/auc_profile_factory.dart';

class _MockAuctionsRepo extends Mock implements AuctionsRepository {}

class _MockProfileRepo extends Mock implements ProfileRepository {}

class _MockArtworkRepo extends Mock implements ArtworkRepository {}

void main() {
  late _MockAuctionsRepo repo;

  setUpAll(() => ApiClient.instance.init());

  setUp(() => repo = _MockAuctionsRepo());

  ProviderContainer container({
    _MockProfileRepo? profileRepo,
    _MockArtworkRepo? artworkRepo,
    bool conPerfil = true,
  }) {
    final c = ProviderContainer(overrides: [
      auctionsRepositoryProvider.overrideWithValue(repo),
      profileProvider.overrideWith(
          (ref) => AucFakeProfileNotifier(conPerfil ? aucProfile() : null)),
      if (profileRepo != null)
        profileRepositoryProvider.overrideWithValue(profileRepo),
      if (artworkRepo != null)
        artworkRepositoryProvider.overrideWithValue(artworkRepo),
    ]);
    addTearDown(c.dispose);
    return c;
  }

  group('AuctionsNotifier', () {
    test('al crearse carga las activas ordenadas por cierre más próximo',
        () async {
      final tarde = aucModel(id: 'tarde', cierre: const Duration(days: 3));
      final pronto = aucModel(id: 'pronto', cierre: const Duration(hours: 1));
      when(() => repo.getAuctions(estado: 'activa'))
          .thenAnswer((_) async => [tarde, pronto]);
      final c = container();

      expect(c.read(auctionsProvider).isLoading, isTrue);
      await Future<void>.delayed(Duration.zero);

      final data = c.read(auctionsProvider).value!;
      expect(data.map((a) => a.id), ['pronto', 'tarde']);
    });

    test('si falla, el estado queda en error y loadActive reintenta',
        () async {
      var llamadas = 0;
      when(() => repo.getAuctions(estado: 'activa')).thenAnswer((_) async {
        llamadas++;
        if (llamadas == 1) throw 'Sin conexión';
        return [aucModel(id: 'ok')];
      });
      final c = container();
      c.read(auctionsProvider);
      await Future<void>.delayed(Duration.zero);

      expect(c.read(auctionsProvider).hasError, isTrue);
      expect(c.read(auctionsProvider).error, 'Sin conexión');

      await c.read(auctionsProvider.notifier).loadActive();

      expect(c.read(auctionsProvider).value!.single.id, 'ok');
    });
  });

  group('auctionDetailProvider', () {
    test('pide el detalle por id al repositorio', () async {
      when(() => repo.getDetail('a9'))
          .thenAnswer((_) async => aucModel(id: 'a9'));
      final c = container();

      final a = await c.read(auctionDetailProvider('a9').future);

      expect(a.id, 'a9');
    });
  });

  group('auctionHistoryProvider', () {
    const participante = AuctionHistoryParams(mode: 'participante');
    const artista = AuctionHistoryParams(mode: 'artista', estado: 'activa');

    test('participante pide participating=true y ordena por cierre reciente',
        () async {
      final viejo = aucModel(id: 'v', cierre: const Duration(days: -5));
      final nuevo = aucModel(id: 'n', cierre: const Duration(days: 2));
      when(() => repo.getAuctions(
            estado: null,
            participating: true,
            mine: false,
          )).thenAnswer((_) async => [viejo, nuevo]);
      final c = container();

      final r = await c.read(auctionHistoryProvider(participante).future);

      expect(r.map((a) => a.id), ['n', 'v']);
    });

    test('artista pide mine=true y descarta las de otros vendedores',
        () async {
      final mia = aucModel(id: 'mia', artistaId: 'u1');
      final ajena = aucModel(id: 'ajena', artistaId: 'otro');
      when(() => repo.getAuctions(
            estado: 'activa',
            participating: false,
            mine: true,
          )).thenAnswer((_) async => [ajena, mia]);
      final c = container();

      final r = await c.read(auctionHistoryProvider(artista).future);

      expect(r.map((a) => a.id), ['mia']);
    });

    test('sin perfil en memoria lo pide al repositorio de perfil', () async {
      final profileRepo = _MockProfileRepo();
      when(profileRepo.getMyProfile).thenAnswer((_) async => aucProfile());
      when(() => repo.getAuctions(
            estado: null,
            participating: true,
            mine: false,
          )).thenAnswer((_) async => [aucModel(id: 'x')]);
      final c = container(profileRepo: profileRepo, conPerfil: false);

      final r = await c.read(auctionHistoryProvider(participante).future);

      expect(r.single.id, 'x');
      verify(profileRepo.getMyProfile).called(1);
    });

    test('sin usuario identificable devuelve vacío y no consulta subastas',
        () async {
      final profileRepo = _MockProfileRepo();
      when(profileRepo.getMyProfile).thenAnswer((_) async => null);
      final c = container(profileRepo: profileRepo, conPerfil: false);

      final r = await c.read(auctionHistoryProvider(participante).future);

      expect(r, isEmpty);
      verifyNever(() => repo.getAuctions(
            estado: any(named: 'estado'),
            participating: any(named: 'participating'),
            mine: any(named: 'mine'),
          ));
    });
  });

  group('myArtworksForAuctionProvider', () {
    test('devuelve solo obras disponibles, la más reciente primero', () async {
      final artworkRepo = _MockArtworkRepo();
      when(() => artworkRepo.getByArtist('maria-torres')).thenAnswer(
        (_) async => [
          aucArtwork(id: 'vieja', creadoEn: DateTime(2025, 1, 1)),
          aucArtwork(id: 'vendida', estado: 'vendida'),
          aucArtwork(id: 'nueva', creadoEn: DateTime(2026, 6, 1)),
        ],
      );
      final c = container(artworkRepo: artworkRepo);

      final r = await c.read(myArtworksForAuctionProvider.future);

      expect(r.map((o) => o.id), ['nueva', 'vieja']);
    });

    test('sin perfil de artista falla con un mensaje claro', () async {
      final profileRepo = _MockProfileRepo();
      when(profileRepo.getMyProfile).thenAnswer((_) async => null);
      final c = container(profileRepo: profileRepo, conPerfil: false);

      await expectLater(
        c.read(myArtworksForAuctionProvider.future),
        throwsA('No se pudo cargar tu perfil.'),
      );
    });

    test('perfil sin slug avisa que no hay perfil de artista', () async {
      final profileRepo = _MockProfileRepo();
      when(profileRepo.getMyProfile)
          .thenAnswer((_) async => aucProfile(id: ''));
      final c = container(profileRepo: profileRepo, conPerfil: false);

      await expectLater(
        c.read(myArtworksForAuctionProvider.future),
        throwsA('No tienes perfil de artista configurado.'),
      );
    });
  });
}
