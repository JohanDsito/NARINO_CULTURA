import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:narino_cultura/features/music_discovery/data/music_discovery_repository.dart';
import 'package:narino_cultura/features/music_discovery/presentation/providers/music_discovery_provider.dart';
import 'package:narino_cultura/features/musicians/domain/musician_model.dart';

class _MockRepo extends Mock implements MusicDiscoveryRepository {}

MusicianModel _m(String slug) => MusicianModel.fromJson({
      'slug': slug,
      'artistic_name': 'Músico $slug',
      'genres': ['Andina'],
    });

void main() {
  late _MockRepo repo;
  late ProviderContainer container;

  setUp(() {
    repo = _MockRepo();
    container = ProviderContainer(
      overrides: [musicDiscoveryRepositoryProvider.overrideWithValue(repo)],
    );
    addTearDown(container.dispose);
    container.listen(musicDiscoveryProvider, (_, __) {});
  });

  MusicDiscoveryNotifier notifier() =>
      container.read(musicDiscoveryProvider.notifier);
  MusicDiscoveryState state() => container.read(musicDiscoveryProvider);

  test('el repositorio por defecto es un MusicDiscoveryRepository real', () {
    final c = ProviderContainer();
    addTearDown(c.dispose);
    expect(c.read(musicDiscoveryRepositoryProvider),
        isA<MusicDiscoveryRepository>());
  });

  test('el estado inicial no ha buscado nada', () {
    expect(state().results, isEmpty);
    expect(state().hasSearched, isFalse);
    expect(state().isLoading, isFalse);
    expect(state().hasError, isFalse);
    expect(state().lastQuery, '');
  });

  test('una consulta vacía o de espacios no llama al repositorio', () async {
    await notifier().search('   ');
    await notifier().search('');

    verifyNever(() => repo.getRecommendations(any()));
    expect(state().hasSearched, isFalse);
  });

  test('search recorta la consulta, carga y guarda los resultados', () async {
    when(() => repo.getRecommendations('andina')).thenAnswer((_) async {
      expect(state().isLoading, isTrue);
      return [_m('a'), _m('b')];
    });

    await notifier().search('  andina ');

    expect(state().isLoading, isFalse);
    expect(state().hasSearched, isTrue);
    expect(state().lastQuery, 'andina');
    expect(state().results.map((m) => m.slug), ['a', 'b']);
    verify(() => repo.getRecommendations('andina')).called(1);
  });

  test('un fallo guarda el mensaje de error y marca la búsqueda', () async {
    when(() => repo.getRecommendations(any())).thenThrow('Sin conexión');

    await notifier().search('rock');

    expect(state().isLoading, isFalse);
    expect(state().hasError, isTrue);
    expect(state().errorMessage, 'Sin conexión');
    expect(state().hasSearched, isTrue);
  });

  test('una búsqueda posterior limpia el error anterior', () async {
    when(() => repo.getRecommendations('mal')).thenThrow('Falló');
    when(() => repo.getRecommendations('bien'))
        .thenAnswer((_) async => [_m('a')]);

    await notifier().search('mal');
    await notifier().search('bien');

    expect(state().hasError, isFalse);
    expect(state().results, hasLength(1));
  });

  test('clear vuelve al estado inicial', () async {
    when(() => repo.getRecommendations(any()))
        .thenAnswer((_) async => [_m('a')]);
    await notifier().search('x');

    notifier().clear();

    expect(state().results, isEmpty);
    expect(state().hasSearched, isFalse);
    expect(state().lastQuery, '');
  });

  group('MusicDiscoveryState.copyWith', () {
    test('conserva lo no indicado y reemplaza lo indicado', () {
      final s = const MusicDiscoveryState()
          .copyWith(lastQuery: 'q', hasSearched: true, isLoading: true);

      expect(s.lastQuery, 'q');
      expect(s.hasSearched, isTrue);
      expect(s.isLoading, isTrue);
      expect(s.results, isEmpty);
    });

    test('errorMessage se conserva salvo clearError', () {
      final s = const MusicDiscoveryState().copyWith(errorMessage: 'e');

      expect(s.copyWith(lastQuery: 'x').errorMessage, 'e');
      expect(s.copyWith(clearError: true).errorMessage, isNull);
      expect(s.copyWith(clearError: true).hasError, isFalse);
    });

    test('results se reemplaza', () {
      final s = const MusicDiscoveryState().copyWith(results: [_m('z')]);
      expect(s.results.single.slug, 'z');
    });
  });
}
