import 'event_types.dart';

/// Lo que la IA lee de un afiche (`suggested_event` de `events/extract-from-flyer/`).
/// Es una sugerencia: la persona la revisa antes de guardar el evento.
class EventSuggestion {
  const EventSuggestion({
    required this.leidoConIa,
    this.titulo,
    this.descripcion,
    this.tipo,
    this.inicio,
    this.fin,
    this.lugar,
  });

  /// `false` cuando el servidor no pudo usar la IA y solo aplicó su heurística:
  /// de una imagen sola no saca nada útil.
  final bool leidoConIa;
  final String? titulo;
  final String? descripcion;

  /// Tipo en minúsculas (`concierto`...), solo si es uno de los de la app.
  final String? tipo;
  final DateTime? inicio;
  final DateTime? fin;
  final String? lugar;

  factory EventSuggestion.fromJson(Map<String, dynamic> json) {
    final raw = json['suggested_event'];
    final s = raw is Map ? raw.cast<String, dynamic>() : const <String, dynamic>{};
    String? texto(String clave) {
      final v = s[clave]?.toString().trim();
      return (v == null || v.isEmpty) ? null : v;
    }

    final tipo = texto('event_type')?.toLowerCase();
    return EventSuggestion(
      leidoConIa: s['source'] == 'ai_service',
      titulo: texto('title'),
      descripcion: texto('description'),
      tipo: EventTypes.all.contains(tipo) ? tipo : null,
      inicio: DateTime.tryParse(s['start_date']?.toString() ?? '')?.toLocal(),
      fin: DateTime.tryParse(s['end_date']?.toString() ?? '')?.toLocal(),
      lugar: texto('location'),
    );
  }
}
