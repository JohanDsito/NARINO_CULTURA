import '../../artworks/domain/artwork_model.dart';
import '../../events/domain/event_model.dart';
import 'evento_recomendado.dart';
import 'obra_recomendada.dart';

/// Respuesta de `GET /api/v1/artworks/recommendations/` (RF31).
class Recomendaciones {
  const Recomendaciones({this.obras = const [], this.eventos = const []});

  factory Recomendaciones.fromJson(Map<String, dynamic> json) {
    List<Map<String, dynamic>> lista(Object? raw) => raw is List
        ? raw.whereType<Map<String, dynamic>>().toList()
        : const [];
    String motivo(Map<String, dynamic> m) =>
        '${m['recommendation_reason'] ?? ''}';
    return Recomendaciones(
      obras: [
        for (final m in lista(json['artworks']))
          ObraRecomendada(ArtworkModel.fromJson(m), motivo(m)),
      ],
      eventos: [
        for (final m in lista(json['events']))
          EventoRecomendado(EventModel.fromJson(m), motivo(m)),
      ],
    );
  }

  final List<ObraRecomendada> obras;
  final List<EventoRecomendado> eventos;

  bool get vacio => obras.isEmpty && eventos.isEmpty;
}
