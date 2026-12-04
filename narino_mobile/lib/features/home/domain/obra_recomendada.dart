import '../../artworks/domain/artwork_model.dart';

/// Una obra recomendada con su motivo (`recommendation_reason` del backend).
class ObraRecomendada {
  const ObraRecomendada(this.obra, this.motivo);

  final ArtworkModel obra;
  final String motivo;
}
