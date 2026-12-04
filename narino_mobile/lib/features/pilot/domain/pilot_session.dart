import 'pilot_task.dart';

/// La prueba piloto guiada de un participante, vista desde su celular.
class PilotSession {
  const PilotSession({
    required this.codigo,
    this.perfil = '',
    required this.enlazada,
    required this.tareas,
    required this.ahora,
    this.actual,
    this.terminada = false,
    this.consentida = false,
    this.respondida = false,
    this.maxAyudas = 2,
  });

  /// El código del participante (P01…), no el de ingreso.
  final String codigo;

  /// Creador, Comprador, Gestor o Más de uno: decide qué preguntas de «Su forma de trabajar hoy» le tocan.
  final String perfil;

  /// Si ya está a nombre de la cuenta con que entró.
  final bool enlazada;
  final List<PilotTask> tareas;

  /// La hora del servidor al responder: el tiempo de la tarea se mide con ella, no con el reloj del celular.
  final DateTime ahora;

  /// El id de la tarea que sigue (`null` al terminar).
  final String? actual;
  final bool terminada;

  /// Firmó el consentimiento: sin él no empieza la T1 (#515).
  final bool consentida;

  /// Respondió el cuestionario del final.
  final bool respondida;
  final int maxAyudas;

  PilotTask? get tareaActual {
    for (final t in tareas) {
      if (t.id == actual) return t;
    }
    return null;
  }

  /// Posición de la tarea actual (1, 2…), para «Tarea 2 de 5».
  int get numeroActual => tareas.indexWhere((t) => t.id == actual) + 1;

  factory PilotSession.fromJson(Map<String, dynamic> json) => PilotSession(
        codigo: (json['code'] ?? '').toString(),
        perfil: (json['profile'] ?? '').toString(),
        enlazada: json['linked'] == true,
        tareas: [
          for (final t in (json['tasks'] as List? ?? const [])) PilotTask.fromJson(Map<String, dynamic>.from(t as Map)),
        ],
        ahora: DateTime.tryParse(json['now']?.toString() ?? '') ?? DateTime.now(),
        actual: json['current']?.toString(),
        terminada: json['finished_at'] != null,
        consentida: json['consented'] == true,
        respondida: json['answered'] == true,
        maxAyudas: (json['max_helps'] as num?)?.toInt() ?? 2,
      );
}
