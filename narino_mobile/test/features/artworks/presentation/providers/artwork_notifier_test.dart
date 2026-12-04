import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:narino_cultura/core/network/faltan_datos_para_vender.dart';
import 'package:narino_cultura/features/artworks/data/artwork_repository.dart';
import 'package:narino_cultura/features/artworks/domain/artwork_model.dart';
import 'package:narino_cultura/features/artworks/domain/artwork_state.dart';
import 'package:narino_cultura/features/artworks/presentation/providers/artwork_provider.dart';

import '../../../../support/test_helpers.dart';

class _MockRepo extends Mock implements ArtworkRepository {}

void main() {
  late _MockRepo repo;
  late ArtworkNotifier n;

  void stubCatalog(List<ArtworkModel> obras, {int? total}) {
    when(() => repo.getCatalog(
              search: any(named: 'search'),
              categoria: any(named: 'categoria'),
              tecnica: any(named: 'tecnica'),
              precioMin: any(named: 'precioMin'),
              precioMax: any(named: 'precioMax'),
              ordenarPor: any(named: 'ordenarPor'),
              page: any(named: 'page'),
            ))
        .thenAnswer(
            (_) async => (artworks: obras, total: total ?? obras.length));
  }

  setUpAll(() => registerFallbackValue(FormData()));

  setUp(() {
    repo = _MockRepo();
    n = ArtworkNotifier(repo);
  });

  group('loadCatalog', () {
    test('éxito: pasa a loaded con las obras y el total', () async {
      stubCatalog([testArtwork(id: '1')], total: 5);
      await n.loadCatalog();
      expect(n.state.status, ArtworkStatus.loaded);
      expect(n.state.artworks.single.id, '1');
      expect(n.state.totalResultados, 5);
      expect(n.state.cargadas, 1);
    });

    test('error: pasa a error con el mensaje', () async {
      when(() => repo.getCatalog(
            search: any(named: 'search'),
            categoria: any(named: 'categoria'),
            tecnica: any(named: 'tecnica'),
            precioMin: any(named: 'precioMin'),
            precioMax: any(named: 'precioMax'),
            ordenarPor: any(named: 'ordenarPor'),
            page: any(named: 'page'),
          )).thenThrow('Sin red');
      await n.loadCatalog();
      expect(n.state.status, ArtworkStatus.error);
      expect(n.state.errorMessage, 'Sin red');
    });

    test('resetFiltros descarta los filtros previos', () async {
      stubCatalog(const []);
      n.state = n.state.copyWith(busqueda: 'x', categoriaFiltro: '2');
      await n.loadCatalog(resetFiltros: true);
      expect(n.state.busqueda, '');
      expect(n.state.categoriaFiltro, isNull);
    });

    test('envía la búsqueda sin tildes y en minúsculas', () async {
      stubCatalog(const []);
      n.state = n.state.copyWith(busqueda: 'ÁÑo Céramica Ü');
      await n.loadCatalog();
      verify(() => repo.getCatalog(
            search: 'ano ceramica u',
            categoria: null,
            tecnica: null,
            precioMin: null,
            precioMax: null,
            ordenarPor: 'fecha',
            page: 1,
          )).called(1);
    });

    test('soloFavoritos filtra las obras no favoritas', () async {
      stubCatalog([
        testArtwork(id: '1'),
        testArtwork(id: '2').copyWith(esFavorito: true),
      ]);
      n.state = n.state.copyWith(soloFavoritos: true);
      await n.loadCatalog();
      expect(n.state.artworks.map((a) => a.id), ['2']);
      expect(n.state.cargadas, 2);
    });
  });

  group('setters de filtros', () {
    setUp(() => stubCatalog(const []));

    Future<void> asentar() => Future<void>.delayed(Duration.zero);

    test('setBusqueda guarda el texto y recarga', () async {
      n.setBusqueda('mascara');
      await asentar();
      expect(n.state.busqueda, 'mascara');
      expect(n.state.status, ArtworkStatus.loaded);
    });

    test('setCategoria asigna y luego quita', () async {
      n.setCategoria('3');
      expect(n.state.categoriaFiltro, '3');
      n.setCategoria(null);
      expect(n.state.categoriaFiltro, isNull);
      await asentar();
    });

    test('setTecnica asigna y luego quita', () async {
      n.setTecnica('Tamo');
      expect(n.state.tecnicaFiltro, 'Tamo');
      n.setTecnica(null);
      expect(n.state.tecnicaFiltro, isNull);
      await asentar();
    });

    test('setRangoPrecio fija y borra el rango', () async {
      n.setRangoPrecio(10, 20);
      expect(n.state.precioMinFiltro, 10);
      expect(n.state.precioMaxFiltro, 20);
      n.setRangoPrecio(null, null);
      expect(n.state.precioMinFiltro, isNull);
      expect(n.state.precioMaxFiltro, isNull);
      await asentar();
    });

    test('setOrden y setSoloFavoritos', () async {
      n.setOrden('precio_desc');
      expect(n.state.ordenarPor, 'precio_desc');
      n.setSoloFavoritos(true);
      expect(n.state.soloFavoritos, isTrue);
      await asentar();
    });

    test('aplicarFiltros fija todo de una vez', () async {
      n.aplicarFiltros(
          categoria: '1',
          tecnica: 'Óleo',
          precioMin: 5,
          precioMax: 9,
          orden: 'relevancia');
      expect(n.state.categoriaFiltro, '1');
      expect(n.state.tecnicaFiltro, 'Óleo');
      expect(n.state.precioMinFiltro, 5);
      expect(n.state.precioMaxFiltro, 9);
      expect(n.state.ordenarPor, 'relevancia');
      await asentar();
    });

    test('limpiarFiltrosPanel conserva la búsqueda', () async {
      n.setBusqueda('abc');
      n.aplicarFiltros(categoria: '1', orden: 'precio_asc');
      n.limpiarFiltrosPanel();
      expect(n.state.busqueda, 'abc');
      expect(n.state.categoriaFiltro, isNull);
      expect(n.state.ordenarPor, 'fecha');
      await asentar();
    });

    test('limpiarFiltros vuelve al estado inicial', () async {
      n.setBusqueda('abc');
      n.setSoloFavoritos(true);
      n.limpiarFiltros();
      expect(n.state.busqueda, '');
      expect(n.state.soloFavoritos, isFalse);
      await asentar();
    });
  });

  group('deleteArtwork', () {
    test('quita la obra y descuenta el total', () async {
      n.state = n.state.copyWith(
        artworks: [testArtwork(id: '1'), testArtwork(id: '2')],
        totalResultados: 2,
      );
      when(() => repo.delete('1')).thenAnswer((_) async {});
      expect(await n.deleteArtwork('1'), isTrue);
      expect(n.state.artworks.map((a) => a.id), ['2']);
      expect(n.state.totalResultados, 1);
    });

    test('si falla devuelve false y guarda el error', () async {
      when(() => repo.delete('1')).thenThrow('No se pudo');
      expect(await n.deleteArtwork('1'), isFalse);
      expect(n.state.errorMessage, 'No se pudo');
    });
  });

  group('publish', () {
    test('antepone la obra publicada y suma al total', () async {
      n.state = n.state
          .copyWith(artworks: [testArtwork(id: 'a')], totalResultados: 1);
      when(() => repo.publish(any()))
          .thenAnswer((_) async => testArtwork(id: 'nueva'));
      final r = await n.publish(FormData());
      expect(r?.id, 'nueva');
      expect(n.state.artworks.map((a) => a.id), ['nueva', 'a']);
      expect(n.state.totalResultados, 2);
    });

    test('si falla devuelve null y guarda el error', () async {
      when(() => repo.publish(any())).thenThrow('Falló');
      expect(await n.publish(FormData()), isNull);
      expect(n.state.errorMessage, 'Falló');
    });

    // V-0037: lo que falta para vender no es un error del formulario: pasa a la pantalla, que lleva a completarlo
    test('si faltan datos para vender lo deja pasar, sin guardar error', () async {
      const faltan = FaltanDatosParaVender('Para vender, primero configura tus envíos.', ['shipping']);
      when(() => repo.publish(any())).thenThrow(faltan);
      await expectLater(n.publish(FormData()), throwsA(same(faltan)));
      expect(n.state.errorMessage, isNull);
    });
  });

  group('update', () {
    test('reemplaza la obra en la lista', () async {
      n.state = n.state
          .copyWith(artworks: [testArtwork(id: 'a'), testArtwork(id: 'b')]);
      when(() => repo.update('a', any()))
          .thenAnswer((_) async => testArtwork(id: 'a', titulo: 'Nuevo'));
      final r = await n.update('a', FormData());
      expect(r?.titulo, 'Nuevo');
      expect(n.state.artworks.first.titulo, 'Nuevo');
      expect(n.state.artworks.last.id, 'b');
    });

    test('si falla devuelve null y guarda el error', () async {
      when(() => repo.update('a', any())).thenThrow('Falló');
      expect(await n.update('a', FormData()), isNull);
      expect(n.state.errorMessage, 'Falló');
    });
  });

  group('providers', () {
    test('categoriesProvider y artworkDetailProvider usan el repositorio',
        () async {
      when(() => repo.getCategories()).thenAnswer((_) async => const []);
      when(() => repo.getDetail('7'))
          .thenAnswer((_) async => testArtwork(id: '7'));
      final c = ProviderContainer(
          overrides: [artworkRepositoryProvider.overrideWithValue(repo)]);
      addTearDown(c.dispose);
      expect(await c.read(categoriesProvider.future), isEmpty);
      expect((await c.read(artworkDetailProvider('7').future)).id, '7');
    });

    test('artistArtworksProvider devuelve vacío si el repositorio falla',
        () async {
      when(() => repo.getByArtist('a')).thenThrow('x');
      when(() => repo.getByArtist('b'))
          .thenAnswer((_) async => [testArtwork(id: '1')]);
      final c = ProviderContainer(
          overrides: [artworkRepositoryProvider.overrideWithValue(repo)]);
      addTearDown(c.dispose);
      expect(await c.read(artistArtworksProvider('a').future), isEmpty);
      expect(await c.read(artistArtworksProvider('b').future), hasLength(1));
    });

    test('artworkRepositoryProvider y artworkProvider se construyen', () {
      final c = ProviderContainer();
      addTearDown(c.dispose);
      expect(c.read(artworkRepositoryProvider), isA<ArtworkRepository>());
      expect(c.read(artworkProvider).status, ArtworkStatus.initial);
    });
  });
}
