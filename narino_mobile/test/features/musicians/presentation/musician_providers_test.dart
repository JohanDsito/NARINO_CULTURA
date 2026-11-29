import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:narino_cultura/features/musicians/domain/musician_model.dart';
import 'package:narino_cultura/features/musicians/presentation/providers/musician_provider.dart';

import '../../../support/cobd_musicos.dart';

Future<void> _esperar() => Future<void>.delayed(Duration.zero);

void main() {
  late CobdRepoMusicos repo;
  late ProviderContainer container;

  MusicianListNotifier lista() => container.read(musicianListProvider.notifier);
  MusicianListState estado() => container.read(musicianListProvider);

  setUp(() {
    repo = CobdRepoMusicos(musicos: [
      cobdMusico(slug: 'a', name: 'A', followers: 5),
      cobdMusico(slug: 'b', name: 'B', isFollowing: true, followers: 0),
    ]);
    container = ProviderContainer(
        overrides: [musicianRepositoryProvider.overrideWithValue(repo)]);
    addTearDown(container.dispose);
  });

  test('el repositorio por defecto existe', () {
    final c = ProviderContainer();
    addTearDown(c.dispose);
    expect(c.read(musicianRepositoryProvider), isNotNull);
  });

  group('MusicianListNotifier', () {
    test('al crearse carga la lista', () async {
      container.read(musicianListProvider);
      expect(estado().isLoading, isTrue);
      await _esperar();
      expect(estado().isLoading, isFalse);
      expect(estado().musicians.map((m) => m.slug), ['a', 'b']);
      expect(repo.consultas.single, {'search': null, 'genre': null, 'city': null});
    });

    test('un error queda en errorMessage', () async {
      repo.error = 'Sin red';
      container.read(musicianListProvider);
      await _esperar();
      expect(estado().hasError, isTrue);
      expect(estado().errorMessage, 'Sin red');
      expect(estado().isLoading, isFalse);
    });

    test('setSearch, setGenre y setCity recargan con el filtro', () async {
      container.read(musicianListProvider);
      await _esperar();

      lista().setSearch('ana');
      await _esperar();
      expect(repo.consultas.last['search'], 'ana');

      lista().setGenre('rock');
      await _esperar();
      expect(repo.consultas.last['genre'], 'rock');
      expect(estado().genreFilter, 'rock');

      lista().setCity('Ipiales');
      await _esperar();
      expect(repo.consultas.last['city'], 'Ipiales');

      lista().setGenre(null);
      lista().setCity(null);
      await _esperar();
      expect(estado().genreFilter, isNull);
      expect(estado().cityFilter, isNull);
    });

    test('clearFilters vuelve al estado inicial y recarga', () async {
      container.read(musicianListProvider);
      await _esperar();
      lista().setSearch('x');
      await _esperar();
      lista().clearFilters();
      await _esperar();
      expect(estado().search, '');
      expect(repo.consultas.last['search'], isNull);
    });

    test('toggleFollow es optimista y suma o resta seguidores', () async {
      container.read(musicianListProvider);
      await _esperar();

      final f = lista().toggleFollow('a');
      expect(estado().musicians.first.isFollowing, isTrue);
      expect(estado().musicians.first.followersCount, 6);
      await f;
      expect(repo.seguidos, ['a']);

      await lista().toggleFollow('b'); // dejaba de seguir; no baja de 0
      expect(estado().musicians.last.isFollowing, isFalse);
      expect(estado().musicians.last.followersCount, 0);
    });

    test('toggleFollow de un slug desconocido no hace nada', () async {
      container.read(musicianListProvider);
      await _esperar();
      await lista().toggleFollow('zzz');
      expect(repo.seguidos, isEmpty);
    });

    test('si falla el servidor revierte el cambio', () async {
      container.read(musicianListProvider);
      await _esperar();
      repo.errorSeguir = 'falló';
      await lista().toggleFollow('a');
      expect(estado().musicians.first.isFollowing, isFalse);
      expect(estado().musicians.first.followersCount, 5);
    });

    test('si falla y la lista cambió, no revienta con el slug ausente',
        () async {
      container.read(musicianListProvider);
      await _esperar();
      repo.errorSeguir = 'falló';
      final f = lista().toggleFollow('a');
      repo.musicos = [];
      await lista().load();
      await f;
      expect(estado().musicians, isEmpty);
    });
  });

  group('providers de detalle', () {
    test('géneros, detalle, obras, reseñas y mi slug vienen del repositorio',
        () async {
      repo
        ..generos = [const MusicGenreModel(id: 1, name: 'Rock', slug: 'rock')]
        ..detalle = cobdMusico(slug: 'x', name: 'Detalle')
        ..obras = [cobdObra()]
        ..resenas = [cobdResena()]
        ..miPerfil = cobdMusico(slug: 'mio');

      expect((await container.read(musicGenresProvider.future)).single.slug,
          'rock');
      expect((await container.read(musicianDetailProvider('x').future)).name,
          'Detalle');
      expect(
          (await container.read(musicianWorksProvider('x').future)).single.id,
          'w1');
      expect(
          (await container.read(musicianReviewsProvider('x').future))
              .single
              .reviewerName,
          'Luis');
      expect(await container.read(myMusicianSlugProvider.future), 'mio');
    });

    test('mi slug es null si aún no tiene perfil', () async {
      expect(await container.read(myMusicianSlugProvider.future), isNull);
    });
  });

  group('SeguidosNotifier', () {
    test('carga los slugs que sigue', () async {
      repo.siguiendo = {'a'};
      container.read(seguidosProvider);
      await _esperar();
      final s = container.read(seguidosProvider);
      expect(s.sigue('a'), isTrue);
      expect(s.inicial, {'a'});
    });

    test('sin sesión o sin red queda vacío', () async {
      repo.error = 'x';
      container.read(seguidosProvider);
      await _esperar();
      expect(container.read(seguidosProvider).actual, isEmpty);
    });

    test('alternar sigue y deja de seguir, conservando lo inicial', () async {
      repo.siguiendo = {'a'};
      final n = container.read(seguidosProvider.notifier);
      await _esperar();

      expect(await n.alternar('b'), isTrue);
      expect(container.read(seguidosProvider).actual, {'a', 'b'});

      expect(await n.alternar('a'), isTrue);
      expect(container.read(seguidosProvider).actual, {'b'});
      expect(container.read(seguidosProvider).inicial, {'a'});
      expect(repo.seguidos, ['b', 'a']);
    });

    test('si falla vuelve al estado anterior y devuelve false', () async {
      final n = container.read(seguidosProvider.notifier);
      await _esperar();
      repo.errorSeguir = 'falló';
      expect(await n.alternar('b'), isFalse);
      expect(container.read(seguidosProvider).actual, isEmpty);
    });
  });
}
