import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:narino_cultura/features/musicians/domain/musician_model.dart';
import 'package:narino_cultura/features/musicians/presentation/providers/musician_provider.dart';
import 'package:narino_cultura/shared/directorio/filtros_directorio.dart';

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
      expect(repo.consultas.single,
          {'search': null, 'filtros': <String, String>{}, 'page': 1});
      expect(estado().total, 2);
      expect(estado().hasMore, isFalse);
    });

    test('un error queda en errorMessage', () async {
      repo.error = 'Sin red';
      container.read(musicianListProvider);
      await _esperar();
      expect(estado().hasError, isTrue);
      expect(estado().errorMessage, 'Sin red');
      expect(estado().isLoading, isFalse);
    });

    test(
        'setSearch y setFiltros recargan con la búsqueda y los filtros (V-0034)',
        () async {
      container.read(musicianListProvider);
      await _esperar();

      lista().setSearch('ana');
      await _esperar();
      expect(repo.consultas.last['search'], 'ana');

      const filtros = FiltrosDirectorio({'genre': 'rock', 'city': 'Ipiales'});
      lista().setFiltros(filtros);
      await _esperar();
      expect(
          repo.consultas.last['filtros'], {'genre': 'rock', 'city': 'Ipiales'});
      expect(estado().filtros, filtros);

      // Los mismos filtros no vuelven a pedir
      final antes = repo.consultas.length;
      lista().setFiltros(
          const FiltrosDirectorio({'city': 'Ipiales', 'genre': 'rock'}));
      await _esperar();
      expect(repo.consultas, hasLength(antes));
    });

    test('pagina: pide la siguiente con los mismos filtros y la agrega',
        () async {
      repo
        ..paginas = [
          [cobdMusico(slug: 'a')],
          [cobdMusico(slug: 'b')],
        ]
        ..total = 2;
      container.read(musicianListProvider);
      await _esperar();
      expect(estado().hasMore, isTrue);
      lista().setFiltros(const FiltrosDirectorio({'is_verified': 'true'}));
      await _esperar();

      lista().loadMore();
      expect(estado().isLoadingMore, isTrue);
      // Mientras llega, otra petición de más no sale
      lista().loadMore();
      await _esperar();
      expect(repo.consultas.last, {
        'search': null,
        'filtros': {'is_verified': 'true'},
        'page': 2
      });
      expect(repo.consultas.where((c) => c['page'] == 2), hasLength(1));
      expect(estado().musicians.map((m) => m.slug), ['a', 'b']);
      expect(estado().page, 2);
      expect(estado().hasMore, isFalse);

      // Sin más páginas no pide nada
      lista().loadMore();
      await _esperar();
      expect(repo.consultas.where((c) => c['page'] == 3), isEmpty);
    });

    test('si falla la página siguiente deja lo cargado y muestra el error',
        () async {
      repo.paginas = [
        [cobdMusico(slug: 'a')],
        [cobdMusico(slug: 'b')],
      ];
      container.read(musicianListProvider);
      await _esperar();
      repo.error = 'Sin red';
      lista().loadMore();
      await _esperar();
      expect(estado().isLoadingMore, isFalse);
      expect(estado().errorMessage, 'Sin red');
      expect(estado().musicians.map((m) => m.slug), ['a']);
    });

    test('una respuesta vieja no pisa a la nueva', () async {
      final puerta = Completer<void>();
      repo.puerta = puerta.future;
      container.read(musicianListProvider);
      repo.puerta = null;
      lista().setSearch('nuevo');
      await _esperar();
      expect(estado().isLoading, isFalse);
      expect(estado().search, 'nuevo');
      // La primera petición (sin búsqueda) llega tarde, con error: se descarta
      repo.error = 'tarde';
      puerta.complete();
      await _esperar();
      expect(estado().hasError, isFalse);
    });

    test('una respuesta vieja que llega bien tampoco pisa a la nueva', () async {
      final puerta = Completer<void>();
      repo.puerta = puerta.future;
      container.read(musicianListProvider);
      repo.puerta = null;
      lista().setSearch('nuevo');
      await _esperar();
      final nuevo = estado();
      expect(nuevo.isLoading, isFalse);

      puerta.complete();
      await _esperar();
      expect(identical(estado(), nuevo), isTrue);
    });

    test('una página siguiente vieja no pisa una búsqueda nueva', () async {
      repo.paginas = [
        [cobdMusico(slug: 'a')],
        [cobdMusico(slug: 'b')],
      ];
      container.read(musicianListProvider);
      await _esperar();
      final puerta = Completer<void>();
      repo.puerta = puerta.future;
      lista().loadMore();
      repo.puerta = null;
      lista().setSearch('x');
      await _esperar();
      expect(estado().musicians.map((m) => m.slug), ['a']);
      puerta.complete();
      await _esperar();
      expect(estado().musicians.map((m) => m.slug), ['a']);
      expect(estado().page, 1);
    });

    test('una página siguiente vieja con error tampoco pisa', () async {
      repo.paginas = [
        [cobdMusico(slug: 'a')],
        [cobdMusico(slug: 'b')],
      ];
      container.read(musicianListProvider);
      await _esperar();
      final puerta = Completer<void>();
      repo.puerta = puerta.future;
      lista().loadMore();
      repo.puerta = null;
      lista().setSearch('x');
      await _esperar();
      repo.error = 'tarde';
      puerta.complete();
      await _esperar();
      expect(estado().hasError, isFalse);
    });

    test('las ciudades para el filtro vienen del repositorio', () async {
      repo.ciudades = ['Ipiales', 'Pasto'];
      expect(await container.read(musicianFilterCitiesProvider.future),
          ['Ipiales', 'Pasto']);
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

    test('alternar es optimista y queda con lo que responde el servidor',
        () async {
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
      expect(
          await container.read(seguidosProvider.notifier).alternar(a), isFalse);
      expect(seguidos().cambios, isEmpty);
    });

    test('olvidar deja que vuelva a mandar el servidor', () async {
      final n = container.read(seguidosProvider.notifier);
      await n.alternar(a);
      n.olvidar();
      expect(seguidos().cambios, isEmpty);
      expect(seguidos().sigue(a), isFalse);
    });

    test('avisa cada cambio que guardó el servidor, no los que fallaron',
        () async {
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
