import 'package:flutter_test/flutter_test.dart';
import 'package:narino_cultura/features/events/domain/events_state.dart';

import '../../../support/cobd_eventos.dart';

void main() {
  group('EventsState', () {
    test('valores iniciales', () {
      const s = EventsState();
      expect(s.status, EventsStatus.initial);
      expect(s.events, isEmpty);
      expect(s.mostrarPasados, isTrue);
      expect(s.isLoading, isFalse);
      expect(s.hasError, isFalse);
    });

    test('isLoading y hasError reflejan el estado', () {
      expect(const EventsState(status: EventsStatus.loading).isLoading, isTrue);
      expect(const EventsState(errorMessage: 'x').hasError, isTrue);
    });

    test('copyWith conserva lo que no se cambia y limpia con las banderas', () {
      const s = EventsState(
        status: EventsStatus.error,
        errorMessage: 'falló',
        tipoFiltro: 'feria',
        filtroArtista: 'ana',
        mostrarPasados: false,
      );

      final igual = s.copyWith();
      expect(igual.errorMessage, 'falló');
      expect(igual.tipoFiltro, 'feria');
      expect(igual.filtroArtista, 'ana');
      expect(igual.mostrarPasados, isFalse);

      final limpio =
          s.copyWith(clearError: true, clearFiltro: true, clearArtista: true);
      expect(limpio.errorMessage, isNull);
      expect(limpio.tipoFiltro, isNull);
      expect(limpio.filtroArtista, isNull);

      final nuevo = s.copyWith(
          status: EventsStatus.success,
          errorMessage: 'otro',
          tipoFiltro: 'taller',
          filtroArtista: 'luis',
          mostrarPasados: true,
          events: [cobdEvento()]);
      expect(nuevo.status, EventsStatus.success);
      expect(nuevo.errorMessage, 'otro');
      expect(nuevo.tipoFiltro, 'taller');
      expect(nuevo.filtroArtista, 'luis');
      expect(nuevo.events, hasLength(1));
    });

    group('filteredEvents', () {
      final eventos = [
        cobdEvento(id: '1', nombre: 'Concierto de Marimba', lugar: 'Tumaco'),
        cobdEvento(
            id: '2',
            nombre: 'Feria',
            lugar: 'Plaza',
            descripcion: 'Artesanías de Nariño'),
        cobdEvento(
            id: '3',
            nombre: 'Noche',
            lugar: 'Teatro',
            artistas: ['Los Pastusos']),
      ];

      List<String> ids(List events, String q) => EventsState(
              events: List.of(events.cast()), filtroArtista: q)
          .filteredEvents
          .map((e) => e.id)
          .toList();

      test('sin búsqueda devuelve todos', () {
        expect(EventsState(events: eventos).filteredEvents, hasLength(3));
        expect(ids(eventos, '  '), hasLength(3));
      });

      test('busca por nombre, lugar, descripción y artistas', () {
        expect(ids(eventos, 'marimba'), ['1']);
        expect(ids(eventos, 'plaza'), ['2']);
        expect(ids(eventos, 'artesanias'), ['2']);
        expect(ids(eventos, 'pastusos'), ['3']);
        expect(ids(eventos, 'inexistente'), isEmpty);
      });

      test('ignora mayúsculas y tildes (á, é, í, ó, ú, ü, ñ)', () {
        final ev = [
          cobdEvento(id: 'a', nombre: 'Niño Dios', lugar: 'Ipiales'),
          cobdEvento(id: 'b', nombre: 'Pingüino', lugar: 'Cañón'),
          cobdEvento(id: 'c', nombre: 'ÁÉÍÓÚ', lugar: 'x'),
        ];
        expect(ids(ev, 'NINO'), ['a']);
        expect(ids(ev, 'pinguino'), ['b']);
        expect(ids(ev, 'canon'), ['b']);
        expect(ids(ev, 'aeiou'), ['c']);
      });
    });
  });
}
