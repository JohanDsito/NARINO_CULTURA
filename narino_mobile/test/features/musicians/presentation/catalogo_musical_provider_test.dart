import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:narino_cultura/features/musicians/presentation/providers/catalogo_musical_provider.dart';
import 'package:narino_cultura/features/musicians/presentation/providers/musician_provider.dart';

import '../../../support/cobd_musicos.dart';

Future<void> _esperar() => Future<void>.delayed(Duration.zero);

void main() {
  late CobdRepoMusicos repo;
  late ProviderContainer container;

  CatalogoMusicalNotifier catalogo() =>
      container.read(catalogoMusicalProvider.notifier);
  CatalogoMusicalState estado() => container.read(catalogoMusicalProvider);

  setUp(() {
    repo = CobdRepoMusicos()
      ..paginasCatalogo = [
        [cobdObraCatalogo(id: 'nueva'), cobdObraCatalogo(id: 'media')],
        [cobdObraCatalogo(id: 'vieja')],
      ]
      ..totalCatalogo = 3;
    container = ProviderContainer(
        overrides: [musicianRepositoryProvider.overrideWithValue(repo)]);
    addTearDown(container.dispose);
  });

  test('la pestaña empieza en arte', () {
    expect(container.read(catalogoEnMusicaProvider), isFalse);
  });

  test('al crearse carga la primera página, en el orden que manda el servidor',
      () async {
    container.read(catalogoMusicalProvider);
    expect(estado().isLoading, isTrue);
    await _esperar();
    expect(estado().isLoading, isFalse);
    expect(estado().obras.map((o) => o.obra.id), ['nueva', 'media']);
    expect((estado().page, estado().total, estado().hasMore), (1, 3, true));
    expect(repo.consultasCatalogo.single, {'search': null, 'page': 1});
  });

  test('loadMore agrega la página siguiente al final y no pide más al terminar',
      () async {
    container.read(catalogoMusicalProvider);
    await _esperar();
    await catalogo().loadMore();
    expect(estado().obras.map((o) => o.obra.id), ['nueva', 'media', 'vieja']);
    expect((estado().page, estado().hasMore), (2, false));
    await catalogo().loadMore();
    expect(repo.consultasCatalogo, hasLength(2));
  });

  test('loadMore no pide nada mientras la primera página sigue cargando',
      () async {
    final puerta = Completer<void>();
    repo.puertaCatalogo = puerta.future;
    container.read(catalogoMusicalProvider);
    await catalogo().loadMore();
    expect(repo.consultasCatalogo, hasLength(1));
    puerta.complete();
  });

  test('un error al cargar queda en errorMessage sin obras', () async {
    repo.errorCatalogo = 'Sin red';
    container.read(catalogoMusicalProvider);
    await _esperar();
    expect(estado().errorMessage, 'Sin red');
    expect(estado().obras, isEmpty);
    repo.errorCatalogo = null;
    await catalogo().load();
    expect(estado().hasError, isFalse);
    expect(estado().obras, hasLength(2));
  });

  test('un error en la página siguiente conserva lo cargado', () async {
    container.read(catalogoMusicalProvider);
    await _esperar();
    repo.errorCatalogo = 'Se cayó';
    await catalogo().loadMore();
    expect(estado().isLoadingMore, isFalse);
    expect(estado().errorMessage, 'Se cayó');
    expect(estado().obras, hasLength(2));
    expect(estado().page, 1);
  });

  test('buscar recarga con la búsqueda; la misma búsqueda no vuelve a pedir',
      () async {
    container.read(catalogoMusicalProvider);
    await _esperar();
    catalogo().setSearch('galeras');
    await _esperar();
    expect(repo.consultasCatalogo.last, {'search': 'galeras', 'page': 1});
    catalogo().setSearch('galeras');
    await _esperar();
    expect(repo.consultasCatalogo, hasLength(2));
    // La página siguiente lleva la búsqueda
    await catalogo().loadMore();
    expect(repo.consultasCatalogo.last, {'search': 'galeras', 'page': 2});
  });

  test('una respuesta vieja no pisa la de una búsqueda más nueva', () async {
    final lenta = Completer<void>();
    repo.puertaCatalogo = lenta.future;
    container.read(catalogoMusicalProvider); // consulta 1, queda esperando
    repo.puertaCatalogo = null;
    repo.paginasCatalogo = [
      [cobdObraCatalogo(id: 'de-la-busqueda')]
    ];
    catalogo().setSearch('x'); // consulta 2, responde ya
    await _esperar();
    expect(estado().obras.single.obra.id, 'de-la-busqueda');
    lenta.complete(); // la vieja trae 'nueva' y 'media'
    await _esperar();
    expect(estado().obras.map((o) => o.obra.id), ['de-la-busqueda']);
  });

  test('un error viejo tampoco pisa la búsqueda nueva', () async {
    final lenta = Completer<void>();
    repo
      ..puertaCatalogo = lenta.future
      ..errorCatalogo = 'viejo';
    container.read(catalogoMusicalProvider);
    repo
      ..puertaCatalogo = null
      ..errorCatalogo = null;
    catalogo().setSearch('x');
    await _esperar();
    lenta.complete();
    await _esperar();
    expect(estado().hasError, isFalse);
  });

  test('una página siguiente que llega después de una búsqueda nueva se descarta',
      () async {
    container.read(catalogoMusicalProvider);
    await _esperar();
    final lenta = Completer<void>();
    repo.puertaCatalogo = lenta.future;
    final mas = catalogo().loadMore(); // queda esperando
    repo.puertaCatalogo = null;
    catalogo().setSearch('otra');
    await _esperar();
    final tras = estado().obras.map((o) => o.obra.id).toList();
    lenta.complete();
    await mas;
    expect(estado().obras.map((o) => o.obra.id).toList(), tras);
  });

  test('un error de una página siguiente vieja se descarta', () async {
    container.read(catalogoMusicalProvider);
    await _esperar();
    final lenta = Completer<void>();
    repo
      ..puertaCatalogo = lenta.future
      ..errorCatalogo = 'viejo';
    final mas = catalogo().loadMore();
    repo
      ..puertaCatalogo = null
      ..errorCatalogo = null;
    catalogo().setSearch('otra');
    await _esperar();
    lenta.complete();
    await mas;
    expect(estado().hasError, isFalse);
  });
}
