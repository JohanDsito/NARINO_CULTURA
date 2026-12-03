import 'package:dio/dio.dart';
import 'package:narino_cultura/features/pilot/data/pilot_service.dart';
import 'package:narino_cultura/features/pilot/domain/pilot_session.dart';

/// Una prueba guiada en JSON, como la manda el backend: [estados] por tarea (por defecto todas pendientes).
Map<String, dynamic> sesionPilotoJson({
  String? actual = 'T1',
  Map<String, String> estados = const {},
  bool enlazada = false,
  bool terminada = false,
  String ahora = '2026-12-02T15:00:00Z',
  String? inicio,
  int ayudas = 0,
}) =>
    {
      'code': 'P01',
      'linked': enlazada,
      'current': actual,
      'finished_at': terminada ? ahora : null,
      'max_helps': 2,
      'now': ahora,
      'tasks': [
        for (final (id, nombre) in [('T1', 'Registrarse y verificar la cuenta'), ('T4', 'Seguir a un artista')])
          {
            'id': id,
            'name': nombre,
            'instruction': 'Instrucción de $id.',
            'max_seconds': 240,
            'status': estados[id] ?? 'pendiente',
            'started_at': estados[id] == 'en_curso' ? (inicio ?? '2026-12-02T14:59:00Z') : null,
            'result': '',
            'helps': id == actual ? ayudas : 0,
          },
      ],
    };

/// [PilotService] en memoria: responde [siguiente] (o lanza [falla]) y anota cada llamada.
class PilotServiceFalso extends PilotService {
  PilotServiceFalso([Map<String, dynamic>? sesion]) : siguiente = sesion ?? sesionPilotoJson();

  Map<String, dynamic> siguiente;
  DioException? falla;

  /// Si está puesta, cada respuesta espera a que se complete (para probar lo que pasa mientras tanto).
  Future<void>? puerta;
  final llamadas = <String>[];
  void Function()? alRechazo;
  int escuchando = 0;

  Future<PilotSession> _responder(String llamada) async {
    llamadas.add(llamada);
    if (puerta != null) await puerta;
    if (falla != null) throw falla!;
    return PilotSession.fromJson(siguiente);
  }

  @override
  Future<PilotSession> ver(String codigo) => _responder('ver $codigo');

  @override
  Future<PilotSession> accion(String codigo, String accion) => _responder('$accion $codigo');

  @override
  void Function() escucharRechazos(void Function() alRechazo) {
    this.alRechazo = alRechazo;
    escuchando++;
    return () => escuchando--;
  }
}

/// Un error HTTP del backend con su `detail`.
DioException errorPiloto(int codigo, [String? detalle]) {
  final opciones = RequestOptions(path: '/api/v1/pilot/X/');
  return DioException(
    requestOptions: opciones,
    response: Response(
      requestOptions: opciones,
      statusCode: codigo,
      data: detalle == null ? null : {'detail': detalle},
    ),
  );
}
