import '../../domain/pilot_session.dart';

/// El modo piloto en el celular: el código de ingreso, la prueba tal como la devolvió el servidor y cuándo llegó.
class PilotUiState {
  const PilotUiState({this.codigo, this.sesion, this.recibida, this.error, this.ocupado = false});

  final String? codigo;
  final PilotSession? sesion;

  /// Hora del celular al recibir [sesion]: con la hora del servidor de esa respuesta se calcula el tiempo en curso.
  final DateTime? recibida;
  final String? error;
  final bool ocupado;

  bool get activo => codigo != null && sesion != null;

  /// Segundos de la tarea en curso a la hora [ahora] del celular, medidos con el reloj del servidor.
  int? segundosEnCurso(DateTime ahora) {
    final inicio = sesion?.tareaActual?.inicio;
    if (inicio == null || recibida == null) return null;
    final horaServidor = sesion!.ahora.add(ahora.difference(recibida!));
    final s = horaServidor.difference(inicio).inSeconds;
    return s < 0 ? 0 : s;
  }
}
