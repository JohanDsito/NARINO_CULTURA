import 'package:dio/dio.dart';

import '../../../core/constants/api_constants.dart';
import '../../../core/network/api_client.dart';
import '../domain/pilot_questionnaire.dart';
import '../domain/pilot_session.dart';
import 'pilot_error_interceptor.dart';

/// La prueba piloto guiada en el backend: el código de ingreso que dio el observador identifica la sesión.
class PilotService {
  PilotService([this._dioInyectado]);

  final Dio? _dioInyectado;

  /// Se pide al usarlo: crear el servicio no exige el cliente de la API ya iniciado.
  Dio get _dio => _dioInyectado ?? ApiClient.instance.dio;

  String _ruta(String codigo, [String accion = '']) =>
      '${ApiConstants.pilot}${Uri.encodeComponent(codigo)}/${accion.isEmpty ? '' : '$accion/'}';

  /// La prueba, con la tarea en curso ya comprobada.
  Future<PilotSession> ver(String codigo) async {
    final r = await _dio.get(_ruta(codigo));
    return PilotSession.fromJson(Map<String, dynamic>.from(r.data as Map));
  }

  /// `start`, `help`, `give-up`, `error` o `search`.
  Future<PilotSession> accion(String codigo, String accion) async {
    final r = await _dio.post(_ruta(codigo, accion), data: const {});
    return PilotSession.fromJson(Map<String, dynamic>.from(r.data as Map));
  }

  /// Deja la prueba a nombre de la cuenta con la sesión iniciada.
  Future<PilotSession> enlazar(String codigo) => accion(codigo, 'link');

  /// El QR o el enlace `/piloto/<token>` (#515): sirve una sola vez y da el código de ingreso, con el que se sigue.
  Future<({String codigo, PilotSession sesion})> canjear(String token) async {
    final r = await _dio.post('${ApiConstants.pilot}link/${Uri.encodeComponent(token)}/', data: const {});
    final json = Map<String, dynamic>.from(r.data as Map);
    return (codigo: (json['join_code'] ?? '').toString(), sesion: PilotSession.fromJson(json));
  }

  /// Los textos del consentimiento y del cuestionario, los mismos de la web.
  Future<PilotQuestionnaire> cuestionario() async {
    final r = await _dio.get('${ApiConstants.pilot}questionnaire/');
    return PilotQuestionnaire.fromJson(Map<String, dynamic>.from(r.data as Map));
  }

  /// El consentimiento (`consent`, antes de la T1) o el cuestionario (`answers`, al terminar las tareas).
  Future<PilotSession> enviar(String codigo, String paso, Map<String, dynamic> datos) async {
    final r = await _dio.post(_ruta(codigo, paso), data: datos);
    return PilotSession.fromJson(Map<String, dynamic>.from(r.data as Map));
  }

  /// Avisa de cada dato que la plataforma rechace. Devuelve cómo dejar de escuchar.
  void Function() escucharRechazos(void Function() alRechazo) {
    final dio = _dio;
    final interceptor = PilotErrorInterceptor(alRechazo);
    dio.interceptors.add(interceptor);
    return () => dio.interceptors.remove(interceptor);
  }
}
