import 'package:flutter_test/flutter_test.dart';
import 'package:narino_cultura/shared/directorio/filtros_directorio.dart';
import 'package:narino_cultura/features/musicians/domain/agrupaciones.dart';
import 'package:narino_cultura/core/utils/json_num.dart';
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
      const filtros = FiltrosDirectorio({'genre': 'g', 'city': 'c'});
      const s = MusicianListState(
          errorMessage: 'x',
          search: 'a',
          filtros: filtros,
          page: 2,
          total: 45,
          hasMore: true,
          isLoadingMore: true);
      final igual = s.copyWith();
      expect(igual.errorMessage, 'x');
      expect(igual.search, 'a');
      expect(igual.filtros, filtros);
      expect(igual.page, 2);
      expect(igual.total, 45);
      expect(igual.hasMore, isTrue);
      expect(igual.isLoadingMore, isTrue);

      expect(s.copyWith(clearError: true).errorMessage, isNull);

      final nuevo = s.copyWith(
          isLoading: true,
          isLoadingMore: false,
          search: 'b',
          filtros: const FiltrosDirectorio(),
          page: 1,
          total: 1,
          hasMore: false,
          musicians: [cobdMusico()]);
      expect(nuevo.isLoading, isTrue);
      expect(nuevo.isLoadingMore, isFalse);
      expect(nuevo.search, 'b');
      expect(nuevo.filtros.vacio, isTrue);
      expect(nuevo.page, 1);
      expect(nuevo.total, 1);
      expect(nuevo.hasMore, isFalse);
      expect(nuevo.musicians, hasLength(1));
    });
  });

  group('SeguidosState', () {
    final seguido = cobdMusico(slug: 'a', isFollowing: true);
    final otro = cobdMusico(slug: 'b');

    test(
        'sin cambios en la sesión, manda lo que trajo cada músico del servidor',
        () {
      const s = SeguidosState();
      expect((s.sigue(seguido), s.sigue(otro)), (true, false));
      expect((s.delta(seguido), s.delta(otro)), (0, 0));
    });

    test(
        'lo que cambió en la sesión manda, y el contador se ajusta respecto al del servidor',
        () {
      const s = SeguidosState(cambios: {'a': false, 'b': true});
      expect((s.sigue(seguido), s.sigue(otro)), (false, true));
      expect((s.delta(seguido), s.delta(otro)), (-1, 1));
    });
  });
}
