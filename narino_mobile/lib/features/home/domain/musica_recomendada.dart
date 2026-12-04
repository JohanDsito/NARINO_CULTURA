import '../../musicians/domain/musician_model.dart';

/// Un tema de «Música recomendada para ti» (V-0033): el tema, su músico y el motivo (RF31).
class MusicaRecomendada {
  const MusicaRecomendada(this.tema, this.musico, this.motivo);

  final MusicalWorkModel tema;
  final MusicianModel musico;
  final String motivo;
}
