import 'dart:async';

import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

import '../../../../core/providers/sin_estado_tras_desechar.dart';
import '../../data/pilot_service.dart';
import '../../domain/pilot_session.dart';
import 'pilot_ui_state.dart';

/// Lleva la prueba piloto guiada en el celular del participante: recuerda el código de ingreso (aunque se cierre la
/// app), comprueba la tarea en curso cada pocos segundos y manda «Empezar», «Necesito ayuda» y «No pude». Los datos
/// que la plataforma rechace durante una tarea cuentan como errores.
class PilotController extends StateNotifier<PilotUiState> with SinEstadoTrasDesechar<PilotUiState> {
  PilotController(
    this._service, {
    FlutterSecureStorage almacen = const FlutterSecureStorage(),
    Duration intervalo = const Duration(seconds: 5),
    DateTime Function() reloj = DateTime.now,
  })  : _almacen = almacen,
        _intervalo = intervalo,
        _reloj = reloj,
        super(const PilotUiState());

  static const clave = 'piloto_codigo';
  static const sinConexion = 'No pudimos conectar con la prueba. Revisa la conexión e intenta de nuevo.';

  final PilotService _service;
  final FlutterSecureStorage _almacen;
  final Duration _intervalo;
  final DateTime Function() _reloj;
  Timer? _sondeo;
  void Function()? _dejarDeEscuchar;

  /// Un botón del participante esperando respuesta: dos toques seguidos no cuentan dos ayudas.
  bool _enVuelo = false;

  /// El último enlace falló sin respuesta del backend: se reintenta en la siguiente consulta.
  bool _enlazarPendiente = false;

  /// Al abrir la app: si había una prueba en curso, sigue.
  Future<void> cargar() async {
    final String? codigo;
    try {
      codigo = await _almacen.read(key: clave);
    } catch (_) {
      // Sin almacenamiento seguro legible, el celular no está en una prueba
      return;
    }
    if (codigo == null) return;
    try {
      _poner(codigo, await _service.ver(codigo));
    } on DioException catch (e) {
      // El código venció o la sesión se borró: el celular sale del modo piloto
      if (e.response?.statusCode == 404) await salir();
    }
  }

  /// Con el código que dicta el observador. Devuelve si quedó dentro de la prueba.
  Future<bool> unirse(String codigo) async {
    final limpio = codigo.trim().toUpperCase();
    state = PilotUiState(ocupado: true, codigo: state.codigo, sesion: state.sesion, recibida: state.recibida);
    try {
      final sesion = await _service.ver(limpio);
      await _almacen.write(key: clave, value: limpio);
      _poner(limpio, sesion);
      return true;
    } on DioException catch (e) {
      state = PilotUiState(error: _mensaje(e));
      return false;
    }
  }

  /// Con el QR o el enlace del observador (#515). Devuelve si quedó dentro de la prueba.
  ///
  /// El enlace sirve una vez. Si se vuelve a abrir (6-dic: dos participantes tocaron otra vez el enlace de WhatsApp y
  /// vieron «ya se usó o venció» estando ya dentro) y este celular ya está en una prueba, sigue en ella.
  Future<bool> canjear(String token) async {
    final antes = state.codigo;
    state = const PilotUiState(ocupado: true);
    try {
      final r = await _service.canjear(token);
      await _almacen.write(key: clave, value: r.codigo);
      _poner(r.codigo, r.sesion);
      return true;
    } on DioException catch (e) {
      final codigo = antes ?? await _codigoGuardado();
      if (codigo != null) {
        try {
          _poner(codigo, await _service.ver(codigo));
          return true;
        } on DioException {
          // La prueba guardada ya no existe: se muestra el motivo del enlace
        }
      }
      state = PilotUiState(error: _mensaje(e));
      return false;
    }
  }

  Future<String?> _codigoGuardado() async {
    try {
      return await _almacen.read(key: clave);
    } catch (_) {
      return null;
    }
  }

  /// El consentimiento firmado. Devuelve los errores por campo (`general` si no son de un campo); vacío si se guardó.
  Future<Map<String, String>> firmar(Map<String, dynamic> datos) => _enviar('consent', datos);

  /// Las respuestas del cuestionario del final, con los mismos errores que [firmar].
  Future<Map<String, String>> responder(Map<String, dynamic> datos) => _enviar('answers', datos);

  Future<Map<String, String>> _enviar(String paso, Map<String, dynamic> datos) async {
    final codigo = state.codigo!;
    try {
      _ponerSiSigue(codigo, await _service.enviar(codigo, paso, datos));
      return const {};
    } on DioException catch (e) {
      return erroresDeEnvio(e);
    }
  }

  /// Los errores de un 400 por campo (el primero de cada lista); el `detail` de un 409, como `general`. Sin respuesta
  /// del servidor, `general` dice que no hay conexión.
  static Map<String, String> erroresDeEnvio(DioException e) {
    final datos = e.response?.data;
    final errores = <String, String>{};
    if (datos is Map) {
      for (final entrada in datos.entries) {
        final valor = entrada.value;
        final mensaje = valor is List ? valor.firstOrNull : valor;
        if (mensaje != null) errores[entrada.key == 'detail' ? 'general' : entrada.key.toString()] = mensaje.toString();
      }
    }
    if (errores.isEmpty) errores['general'] = sinConexion;
    return errores;
  }

  Future<void> empezar() => _accion('start', boton: true);

  /// «Tarea finalizada, siguiente» (6-dic): por si la comprobación automática no se vio, el backend revisa en ese
  /// momento lo que hizo la cuenta. Devuelve si la dio por terminada; si no, el error dice qué falta.
  Future<bool> tareaFinalizada() => _accion('finish', boton: true);

  Future<void> pedirAyuda() => _accion('help', boton: true);

  Future<void> noPude() => _accion('give-up', boton: true);

  /// Un dato rechazado por la plataforma: cuenta como error si hay una tarea en curso.
  void reportarError() {
    if (state.sesion?.tareaActual?.enCurso == true) _accion('error');
  }

  /// La búsqueda de músicos en lenguaje natural mostró resultados: es la segunda parte de la T4.
  void marcarBusqueda() {
    final tarea = state.sesion?.tareaActual;
    if (tarea != null && tarea.id == 'T4' && tarea.enCurso) _accion('search');
  }

  /// Al iniciar sesión en el modo piloto: la prueba queda a nombre de esa cuenta para comprobar sus tareas. Se manda en
  /// cada inicio de sesión, aunque la prueba ya estuviera enlazada (6-dic: si antes entró otra cuenta, la prueba seguía a
  /// su nombre y la tarea nunca se daba por terminada). Si falla sin que el backend lo rechace, lo intenta de nuevo con
  /// la siguiente consulta.
  Future<void> enlazar() async {
    final codigo = state.codigo;
    if (codigo == null) return;
    _enlazarPendiente = true;
    try {
      final sesion = await _service.enlazar(codigo);
      _enlazarPendiente = false;
      _ponerSiSigue(codigo, sesion);
    } on DioException catch (e) {
      if (e.response?.statusCode == 409) _enlazarPendiente = false;
      if (mounted && state.codigo == codigo) _ponerError(_mensaje(e));
    }
  }

  Future<void> salir() async {
    _parar();
    await _almacen.delete(key: clave);
    state = const PilotUiState();
  }

  /// Devuelve si el backend la aceptó.
  Future<bool> _accion(String accion, {bool boton = false}) async {
    final codigo = state.codigo;
    if (codigo == null || (boton && _enVuelo)) return false;
    if (boton) {
      _enVuelo = true;
      state = PilotUiState(codigo: codigo, sesion: state.sesion, recibida: state.recibida, ocupado: true);
    }
    try {
      _ponerSiSigue(codigo, await _service.accion(codigo, accion));
      return true;
    } on DioException catch (e) {
      if (state.codigo == codigo) _ponerError(_mensaje(e));
      return false;
    } finally {
      if (boton) _enVuelo = false;
    }
  }

  Future<void> _refrescar(String codigo) async {
    if (_enlazarPendiente) return enlazar();
    try {
      _ponerSiSigue(codigo, await _service.ver(codigo));
    } on DioException {
      // Sin red un momento: lo intenta de nuevo en el siguiente ciclo
    }
  }

  void _poner(String codigo, PilotSession sesion) {
    if (!mounted) return;
    _dejarDeEscuchar ??= _service.escucharRechazos(reportarError);
    state = PilotUiState(codigo: codigo, sesion: sesion, recibida: _reloj());
    final enCurso = sesion.tareaActual?.enCurso == true;
    if (enCurso) {
      _sondeo ??= Timer.periodic(_intervalo, (_) => _refrescar(codigo));
    } else {
      _sondeo?.cancel();
      _sondeo = null;
    }
  }

  /// Una respuesta que llega después de salir del modo piloto no vuelve a meter al celular en la prueba.
  /// Solo si el celular sigue en esa prueba: no si salió, ni si el control ya se desechó (leer `state` lanzaría).
  void _ponerSiSigue(String codigo, PilotSession sesion) {
    if (mounted && state.codigo == codigo) _poner(codigo, sesion);
  }

  void _ponerError(String error) {
    state = PilotUiState(codigo: state.codigo, sesion: state.sesion, recibida: state.recibida, error: error);
  }

  String _mensaje(DioException e) {
    final datos = e.response?.data;
    if (datos is Map && datos['detail'] != null) return datos['detail'].toString();
    return sinConexion;
  }

  void _parar() {
    _sondeo?.cancel();
    _sondeo = null;
    _dejarDeEscuchar?.call();
    _dejarDeEscuchar = null;
  }

  @override
  void dispose() {
    _parar();
    super.dispose();
  }
}
