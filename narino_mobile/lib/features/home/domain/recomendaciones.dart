import '../../artworks/domain/artwork_model.dart';
import '../../events/domain/event_model.dart';
import 'evento_recomendado.dart';
import 'obra_recomendada.dart';
import '../../musicians/domain/musician_model.dart';
import 'musica_recomendada.dart';

/// Respuesta de `GET /api/v1/artworks/recommendations/` (RF31): obras, eventos y música.
class Recomendaciones {
  const Recomendaciones({this.obras = const [], this.eventos = const [], this.musica = const []});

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
      // Una versión anterior del backend no manda `music`: queda vacía
      musica: [
        for (final m in lista(json['music']))
          if (m['musician'] is Map<String, dynamic>)
            MusicaRecomendada(
              MusicalWorkModel.fromJson(m),
              MusicianModel.fromJson(m['musician'] as Map<String, dynamic>),
              motivo(m),
            ),
      ],
    );
  }

  final List<ObraRecomendada> obras;
  final List<EventoRecomendado> eventos;

  /// Temas de músicos (V-0033), con su propia franja en el inicio.
  final List<MusicaRecomendada> musica;

  bool get vacio => obras.isEmpty && eventos.isEmpty;
}
