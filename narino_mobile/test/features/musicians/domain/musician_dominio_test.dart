import 'package:flutter_test/flutter_test.dart';
import 'package:narino_cultura/features/musicians/domain/agrupaciones.dart';
import 'package:narino_cultura/features/musicians/domain/json_parsing.dart';
import 'package:narino_cultura/features/musicians/domain/musician_list_state.dart';
import 'package:narino_cultura/features/musicians/domain/seguidos_state.dart';

import '../../../support/cobd_musicos.dart';

void main() {
  group('parseJsonInt', () {
    test('convierte int, num, texto y usa el valor de respaldo', () {
      expect(parseJsonInt(null), 0);
      expect(parseJsonInt(null, 7), 7);
      expect(parseJsonInt(5), 5);
      expect(parseJsonInt(5.9), 5);
      expect(parseJsonInt('12'), 12);
      expect(parseJsonInt('abc'), 0);
      expect(parseJsonInt('abc', 3), 3);
    });
  });

  group('formatoAgrupacion', () {
    test('traduce el código del backend y tolera minúsculas', () {
      expect(formatoAgrupacion('BANDA'), 'Banda');
      expect(formatoAgrupacion('dj'), 'DJ');
      expect(formatoAgrupacion('DUO'), 'Dúo');
      expect(formatoAgrupacion('XX'), '');
      expect(formatoAgrupacion(null), '');
    });
  });

  group('MusicianModel', () {
    test('copyWith solo cambia seguir y seguidores', () {
      final m = cobdMusico(isFollowing: false, followers: 3);
      final c = m.copyWith(isFollowing: true, followersCount: 4);
      expect(c.isFollowing, isTrue);
      expect(c.followersCount, 4);
      expect(c.name, m.name);
      expect(c.slug, m.slug);
      expect(c.genres, m.genres);

      final igual = m.copyWith();
      expect(igual.isFollowing, isFalse);
      expect(igual.followersCount, 3);
    });
  });

  group('MusicianListState', () {
    test('valores iniciales y hasError', () {
      const s = MusicianListState();
      expect(s.musicians, isEmpty);
      expect(s.isLoading, isFalse);
      expect(s.hasError, isFalse);
      expect(const MusicianListState(errorMessage: 'x').hasError, isTrue);
    });

    test('copyWith conserva y limpia con las banderas', () {
      const s = MusicianListState(
          errorMessage: 'x', search: 'a', genreFilter: 'g', cityFilter: 'c');
      final igual = s.copyWith();
      expect(igual.errorMessage, 'x');
      expect(igual.search, 'a');
      expect(igual.genreFilter, 'g');
      expect(igual.cityFilter, 'c');

      final limpio = s.copyWith(
          clearError: true, clearGenreFilter: true, clearCityFilter: true);
      expect(limpio.errorMessage, isNull);
      expect(limpio.genreFilter, isNull);
      expect(limpio.cityFilter, isNull);

      final nuevo = s.copyWith(
          isLoading: true,
          search: 'b',
          genreFilter: 'h',
          cityFilter: 'd',
          musicians: [cobdMusico()]);
      expect(nuevo.isLoading, isTrue);
      expect(nuevo.search, 'b');
      expect(nuevo.genreFilter, 'h');
      expect(nuevo.cityFilter, 'd');
      expect(nuevo.musicians, hasLength(1));
    });
  });

  group('SeguidosState', () {
    test('sigue consulta el conjunto actual', () {
      const s = SeguidosState(inicial: {'a'}, actual: {'a', 'b'});
      expect(s.sigue('b'), isTrue);
      expect(s.sigue('z'), isFalse);
    });

    test('delta compara con lo que dijo el servidor', () {
      const s = SeguidosState(inicial: {'a'}, actual: {'b'});
      // 'a': estaba y ya no -> -1 ; 'b': no estaba y ahora sí -> +1
      expect(s.delta('a', servidorDiceQueSigue: false), -1);
      expect(s.delta('b', servidorDiceQueSigue: false), 1);
      // El detalle dice que lo sigue y sigue -> 0.
      const t = SeguidosState(inicial: {}, actual: {'c'});
      expect(t.delta('c', servidorDiceQueSigue: true), 0);
      expect(t.delta('d', servidorDiceQueSigue: false), 0);
    });
  });
}
