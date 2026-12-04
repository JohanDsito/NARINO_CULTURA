/// Los textos del consentimiento y del cuestionario del piloto (#515), como los da `GET /api/v1/pilot/questionnaire/`.
/// Son los mismos de la web y del `Formato_participante.docx`: la app no los repite.
class PilotQuestionnaire {
  const PilotQuestionnaire({
    required this.consentimiento,
    required this.preguntas,
    required this.itemsSus,
    required this.fotos,
    required this.usoApps,
    required this.siTalVezNo,
    required this.comparativa,
  });

  final String consentimiento;

  /// Títulos y ayudas por clave: `nombre`, `sus`, `minObra`…
  final Map<String, String> preguntas;
  final List<String> itemsSus;
  final List<String> fotos;
  final List<String> usoApps;
  final List<String> siTalVezNo;

  /// Las preguntas de «Su forma de trabajar hoy» que le tocan a cada perfil.
  final Map<String, List<String>> comparativa;

  /// El texto de la pregunta [clave]; si el backend no la trae, la clave (nunca una pantalla rota).
  String p(String clave) => preguntas[clave] ?? clave;

  static List<String> _lista(Object? valor) => [for (final v in (valor as List? ?? const [])) v.toString()];

  factory PilotQuestionnaire.fromJson(Map<String, dynamic> json) => PilotQuestionnaire(
        consentimiento: (json['consent_text'] ?? '').toString(),
        preguntas: {
          for (final e in (json['questions'] as Map? ?? const {}).entries) e.key.toString(): e.value.toString(),
        },
        itemsSus: _lista(json['sus_items']),
        fotos: _lista(json['photos']),
        usoApps: _lista(json['app_usage']),
        siTalVezNo: _lista(json['yes_maybe_no']),
        comparativa: {
          for (final e in (json['comparison'] as Map? ?? const {}).entries) e.key.toString(): _lista(e.value),
        },
      );
}
