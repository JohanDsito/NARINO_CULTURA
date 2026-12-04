import 'package:flutter_test/flutter_test.dart';
import 'package:narino_cultura/features/events/domain/event_suggestion.dart';

void main() {
  Map<String, dynamic> respuesta(Map<String, dynamic> evento) => {
        'suggested_event': evento,
        'draft_created': false,
        'event': null,
      };

  test('lee la sugerencia de la IA', () {
    final s = EventSuggestion.fromJson(respuesta({
      'title': ' Noche de Marimba ',
      'description': 'Con invitados',
      'event_type': 'CONCIERTO',
      'start_date': '2030-05-01T19:00:00Z',
      'end_date': '2030-05-01T22:00:00Z',
      'location': 'Teatro Imperial',
      'is_published': false,
      'source': 'ai_service',
    }));

    expect(s.leidoConIa, isTrue);
    expect(s.titulo, 'Noche de Marimba');
    expect(s.descripcion, 'Con invitados');
    expect(s.tipo, 'concierto');
    expect(s.inicio, DateTime.utc(2030, 5, 1, 19).toLocal());
    expect(s.fin, DateTime.utc(2030, 5, 1, 22).toLocal());
    expect(s.lugar, 'Teatro Imperial');
  });

  test('lo que viene vacío o desconocido queda sin valor', () {
    final s = EventSuggestion.fromJson(respuesta({
      'title': '  ',
      'description': '',
      'event_type': 'CARNAVAL',
      'start_date': null,
      'end_date': 'no es fecha',
      'location': null,
      'source': 'ai_service',
    }));

    expect(s.titulo, isNull);
    expect(s.descripcion, isNull);
    expect(s.tipo, isNull);
    expect(s.inicio, isNull);
    expect(s.fin, isNull);
    expect(s.lugar, isNull);
  });

  test('con heurística no se considera leído con IA', () {
    final s = EventSuggestion.fromJson(
        respuesta({'title': 'Evento cultural', 'source': 'heuristic'}));
    expect(s.leidoConIa, isFalse);
  });

  test('sin suggested_event devuelve una sugerencia vacía', () {
    final s = EventSuggestion.fromJson({'detail': 'raro'});
    expect(s.leidoConIa, isFalse);
    expect(s.titulo, isNull);
  });
}
