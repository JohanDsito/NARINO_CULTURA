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
    SeguidosState seguidos() => container.read(seguidosProvider);
    final a = cobdMusico(slug: 'a', followers: 5);
    final b = cobdMusico(slug: 'b', isFollowing: true, followers: 1);

    test('no pide nada al crearse: el estado sale de cada músico', () {
      expect(seguidos().cambios, isEmpty);
      expect((seguidos().sigue(a), seguidos().sigue(b)), (false, true));
      expect(repo.seguidos, isEmpty);
    });

    test('alternar es optimista y queda con lo que responde el servidor', () async {
      final n = container.read(seguidosProvider.notifier);
      final f = n.alternar(a);
      expect(seguidos().sigue(a), isTrue);
      expect(seguidos().delta(a), 1);
      expect(await f, isTrue);
      expect(seguidos().cambios, {'a': true});

      expect(await n.alternar(b), isTrue);
      expect(seguidos().sigue(b), isFalse);
      expect(seguidos().delta(b), -1);
      expect(repo.seguidos, ['a', 'b']);
    });

    test('si el servidor responde otra cosa, manda el servidor', () async {
      // Ya lo seguía desde otro dispositivo: el músico en pantalla decía que no
      repo.siguiendo = {'a'};
      await container.read(seguidosProvider.notifier).alternar(a);
      expect(seguidos().sigue(a), isFalse);
    });

    test('si falla vuelve al estado anterior y devuelve false', () async {
      repo.errorSeguir = 'falló';
      expect(await container.read(seguidosProvider.notifier).alternar(a), isFalse);
      expect(seguidos().cambios, isEmpty);
    });

    test('olvidar deja que vuelva a mandar el servidor', () async {
      final n = container.read(seguidosProvider.notifier);
      await n.alternar(a);
      n.olvidar();
      expect(seguidos().cambios, isEmpty);
      expect(seguidos().sigue(a), isFalse);
    });

    test('avisa cada cambio que guardó el servidor, no los que fallaron', () async {
      var avisos = 0;
      final n = SeguidosNotifier(repo, alCambiar: () => avisos++);
      addTearDown(n.dispose);
      await n.alternar(a);
      repo.errorSeguir = 'falló';
      await n.alternar(b);
      expect(avisos, 1);
    });
  });
}
