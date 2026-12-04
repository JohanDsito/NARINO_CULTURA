import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:narino_cultura/features/artists/data/artist_directory_repository.dart';
import 'package:narino_cultura/features/artists/presentation/providers/artist_directory_provider.dart';
import 'package:narino_cultura/features/profile/domain/profile_model.dart';

ProfileModel perfil(String slug) => ProfileModel.fromJson({
      'slug': slug,
      'artistic_name': slug.toUpperCase(),
      'discipline': 'Pintura'
    });

/// Repositorio controlado por la prueba: cada llamada espera su puerta.
class FakeDirectorio extends ArtistDirectoryRepository {
  final List<({String? search, int page})> llamadas = [];

  /// Los filtros de cada llamada, en el mismo orden.
  final List<Map<String, String>> filtrosPedidos = [];
  final List<Completer<ArtistPage>> puertas = [];

  @override
  Future<ArtistPage> getArtists(
      {String? search, int page = 1, Map<String, String> filtros = const {}}) {
    llamadas.add((search: search, page: page));
    filtrosPedidos.add(filtros);
    final c = Completer<ArtistPage>();
    puertas.add(c);
    return c.future;
  }

  static ArtistPage pagina(List<String> slugs,
          {int total = 99, bool hasMore = true}) =>
      (
        artists: [for (final s in slugs) perfil(s)],
        total: total,
        hasMore: hasMore
      );
}

void main() {
  late FakeDirectorio repo;
  late ProviderContainer c;

  ArtistDirectoryState estado() => c.read(artistDirectoryProvider);
  ArtistDirectoryNotifier notifier() =>
      c.read(artistDirectoryProvider.notifier);

  setUp(() {
    repo = FakeDirectorio();
    c = ProviderContainer(
        overrides: [artistDirectoryRepositoryProvider.overrideWithValue(repo)]);
    addTearDown(c.dispose);
    c.listen(artistDirectoryProvider, (_, __) {});
  });

  Future<void> cargarPrimera([List<String> slugs = const ['a', 'b']]) async {
    notifier();
    repo.puertas.last.complete(FakeDirectorio.pagina(slugs));
    await Future<void>.delayed(Duration.zero);
  }

  test('al crearse carga la primera página', () async {
    notifier();
    expect(estado().isLoading, isTrue);
    expect(repo.llamadas.single, (search: null, page: 1));

    repo.puertas.single.complete(FakeDirectorio.pagina(['a', 'b'], total: 40));
    await Future<void>.delayed(Duration.zero);

    expect(estado().isLoading, isFalse);
    expect(estado().artists.map((a) => a.id), ['a', 'b']);
    expect(estado().page, 1);
    expect(estado().total, 40);
    expect(estado().hasMore, isTrue);
  });

  test('un error al cargar deja la lista vacía con el mensaje', () async {
    notifier();
    repo.puertas.single.completeError('Sin conexión.');
    await Future<void>.delayed(Duration.zero);
    expect(estado().hasError, isTrue);
    expect(estado().errorMessage, 'Sin conexión.');
    expect(estado().artists, isEmpty);
  });

  test('loadMore agrega la página siguiente al final', () async {
    await cargarPrimera();
    final f = notifier().loadMore();
    expect(estado().isLoadingMore, isTrue);
    expect(repo.llamadas.last, (search: null, page: 2));

    repo.puertas.last
        .complete(FakeDirectorio.pagina(['c'], total: 3, hasMore: false));
    await f;

    expect(estado().artists.map((a) => a.id), ['a', 'b', 'c']);
    expect(estado().page, 2);
    expect(estado().hasMore, isFalse);
    expect(estado().isLoadingMore, isFalse);
  });

  test('loadMore no hace nada sin más páginas, cargando o ya cargando más',
      () async {
    notifier();
    await notifier().loadMore(); // todavía cargando la primera
    expect(repo.llamadas, hasLength(1));

    repo.puertas.last.complete(FakeDirectorio.pagina(['a'], hasMore: false));
    await Future<void>.delayed(Duration.zero);
    await notifier().loadMore(); // no hay más páginas
    expect(repo.llamadas, hasLength(1));
  });

  test('no pide dos veces la misma página mientras llega', () async {
    await cargarPrimera();
    final f = notifier().loadMore();
    await notifier().loadMore();
    expect(repo.llamadas, hasLength(2));
    repo.puertas.last.complete(FakeDirectorio.pagina(['c']));
    await f;
  });

  test(
      'un fallo en la página siguiente conserva lo cargado y permite reintentar',
      () async {
    await cargarPrimera();
    final f = notifier().loadMore();
    repo.puertas.last.completeError('Sin conexión.');
    await f;

    expect(estado().artists, hasLength(2));
    expect(estado().errorMessage, 'Sin conexión.');
    expect(estado().isLoadingMore, isFalse);

    final g = notifier().loadMore();
    expect(repo.llamadas.last, (search: null, page: 2));
    expect(estado().hasError, isFalse);
    repo.puertas.last.complete(FakeDirectorio.pagina(['c'], hasMore: false));
    await g;
    expect(estado().artists, hasLength(3));
  });

  test('buscar vuelve a la primera página con el texto', () async {
    await cargarPrimera();
    notifier().setSearch('ana');
    expect(estado().search, 'ana');
    expect(repo.llamadas.last, (search: 'ana', page: 1));
    repo.puertas.last
        .complete(FakeDirectorio.pagina(['ana'], total: 1, hasMore: false));
    await Future<void>.delayed(Duration.zero);

    expect(estado().artists.map((a) => a.id), ['ana']);
    expect(estado().page, 1);

    final antes = repo.llamadas.length;
    notifier().setSearch('ana');
    expect(repo.llamadas, hasLength(antes));
  });

  test('una respuesta vieja no pisa la búsqueda nueva', () async {
    notifier();
    final vieja = repo.puertas.last;
    notifier().setSearch('luis');
    final nueva = repo.puertas.last;

    nueva.complete(FakeDirectorio.pagina(['luis'], hasMore: false));
    await Future<void>.delayed(Duration.zero);
    vieja.complete(FakeDirectorio.pagina(['otro'], hasMore: false));
    await Future<void>.delayed(Duration.zero);

    expect(estado().artists.map((a) => a.id), ['luis']);
  });

  test('un error viejo tampoco pisa la búsqueda nueva', () async {
    notifier();
    final vieja = repo.puertas.last;
    notifier().setSearch('luis');
    repo.puertas.last.complete(FakeDirectorio.pagina(['luis'], hasMore: false));
    await Future<void>.delayed(Duration.zero);
    vieja.completeError('tarde');
    await Future<void>.delayed(Duration.zero);
    expect(estado().hasError, isFalse);
    expect(estado().artists, hasLength(1));
  });

  test('una página siguiente que llega tras una búsqueda nueva se descarta',
      () async {
    await cargarPrimera();
    final f = notifier().loadMore();
    final paginaVieja = repo.puertas.last;
    notifier().setSearch('luis');
    paginaVieja.complete(FakeDirectorio.pagina(['c']));
    await f;
    repo.puertas.last.complete(FakeDirectorio.pagina(['luis'], hasMore: false));
    await Future<void>.delayed(Duration.zero);
    expect(estado().artists.map((a) => a.id), ['luis']);
  });

  test(
      'un fallo de página siguiente que llega tras una búsqueda nueva se descarta',
      () async {
    await cargarPrimera();
    final f = notifier().loadMore();
    final paginaVieja = repo.puertas.last;
    notifier().setSearch('luis');
    paginaVieja.completeError('tarde');
    await f;
    expect(estado().hasError, isFalse);
  });

  test('si se descarta el provider mientras llega la respuesta, no falla',
      () async {
    final local = ProviderContainer(
        overrides: [artistDirectoryRepositoryProvider.overrideWithValue(repo)]);
    final sub = local.listen(artistDirectoryProvider, (_, __) {});
    final puerta = repo.puertas.last;
    sub.close();
    local.dispose();
    puerta.complete(FakeDirectorio.pagina(['a']));
    await Future<void>.delayed(Duration.zero);

    final local2 = ProviderContainer(
        overrides: [artistDirectoryRepositoryProvider.overrideWithValue(repo)]);
    final sub2 = local2.listen(artistDirectoryProvider, (_, __) {});
    final puerta2 = repo.puertas.last;
    sub2.close();
    local2.dispose();
    puerta2.completeError('x');
    await Future<void>.delayed(Duration.zero);
  });

  test('el repositorio por defecto se crea solo', () {
    final solo = ProviderContainer();
    addTearDown(solo.dispose);
    expect(solo.read(artistDirectoryRepositoryProvider),
        isA<ArtistDirectoryRepository>());
  });

  test('V-0034: las opciones de los filtros vienen del repositorio', () async {
    final local = ProviderContainer(overrides: [
      artistDirectoryRepositoryProvider.overrideWithValue(_ConOpciones())
    ]);
    addTearDown(local.dispose);
    final o = await local.read(artistFilterOptionsProvider.future);
    expect(o.ciudades, ['Pasto']);
  });
}

class _ConOpciones extends ArtistDirectoryRepository {
  @override
  Future<OpcionesFiltroArtistas> getFilterOptions() async =>
      const OpcionesFiltroArtistas(ciudades: ['Pasto']);
}
