import '../../events/domain/event_model.dart';

/// Un evento recomendado con su motivo (`recommendation_reason` del backend).
class EventoRecomendado {
  const EventoRecomendado(this.evento, this.motivo);

  final EventModel evento;
  final String motivo;
}
