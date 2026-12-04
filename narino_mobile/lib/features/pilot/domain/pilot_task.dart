import 'pilot_task_data.dart';

/// Una tarea de la prueba piloto guiada (T1 a T7), como la devuelve `GET /api/v1/pilot/<código>/`.
class PilotTask {
  const PilotTask({
    required this.id,
    required this.nombre,
    required this.instruccion,
    required this.maximo,
    required this.estado,
    this.inicio,
    this.resultado = '',
    this.ayudas = 0,
    this.datos,
  });

  final String id;
  final String nombre;
  final String instruccion;

  /// Tiempo máximo en segundos (Tabla 38).
  final int maximo;

  /// `pendiente`, `en_curso`, `terminada` o `no_pudo`.
  final String estado;
  final DateTime? inicio;

  /// S, A, N o vacío mientras no termina.
  final String resultado;
  final int ayudas;

  /// «Datos para esta tarea» (V-0036), o `null` si no necesita (T1 y T2).
  final PilotTaskData? datos;

  bool get enCurso => estado == 'en_curso';

  factory PilotTask.fromJson(Map<String, dynamic> json) => PilotTask(
        id: json['id'].toString(),
        nombre: (json['name'] ?? '').toString(),
        instruccion: (json['instruction'] ?? '').toString(),
        maximo: (json['max_seconds'] as num?)?.toInt() ?? 0,
        estado: (json['status'] ?? 'pendiente').toString(),
        inicio: DateTime.tryParse(json['started_at']?.toString() ?? ''),
        resultado: (json['result'] ?? '').toString(),
        ayudas: (json['helps'] as num?)?.toInt() ?? 0,
        datos: PilotTaskData.fromJson(json['data']),
      );
}
