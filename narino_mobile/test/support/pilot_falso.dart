import 'package:dio/dio.dart';
import 'package:narino_cultura/features/pilot/data/pilot_service.dart';
import 'package:narino_cultura/features/pilot/domain/pilot_questionnaire.dart';
import 'package:narino_cultura/features/pilot/domain/pilot_session.dart';

/// Una prueba guiada en JSON, como la manda el backend: [estados] por tarea (por defecto todas pendientes).
Map<String, dynamic> sesionPilotoJson({
  String? actual = 'T1',
  Map<String, String> estados = const {},
  bool enlazada = false,
  bool terminada = false,
  bool consentida = true,
  bool respondida = false,
  String perfil = 'Creador',
  String ahora = '2026-12-02T15:00:00Z',
  String? inicio,
  int ayudas = 0,
  Map<String, Map<String, dynamic>> datos = const {},
}) =>
    {
      'code': 'P01',
      'profile': perfil,
      'linked': enlazada,
      'consented': consentida,
      'answered': respondida,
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
            'data': datos[id],
          },
      ],
    };

/// Los «Datos para esta tarea» de la T5 (V-0036), como los arma `pilot_task_data.para_tarea`.
Map<String, dynamic> datosT5Json() => {
      'items': [
        {'label': 'Obra', 'value': 'Cuy de barro'},
      ],
      'notes': ['Al pagar, Wompi te devuelve a la plataforma. Espera unos segundos hasta que diga «¡Pago confirmado!».'],
      'payment': {
        'title': 'Pago de prueba: no se cobra dinero real',
        'items': [
          {'label': 'Número de tarjeta', 'value': '4242 4242 4242 4242'},
          {'label': 'CVC', 'value': 'Cualquiera de 3 dígitos, por ejemplo 123'},
        ],
        'notes': [
          'Wompi se abre en otra página, donde no ves estos datos.',
          'Si el pago te pide otros datos (documento, correo o teléfono), escribe los tuyos o datos de ejemplo.',
        ],
      },
      'links': [],
      'page': {'label': 'Ver la obra', 'path': '/artworks/obra-1'},
    };

/// Los textos del consentimiento y del cuestionario, como los manda `GET pilot/questionnaire/`.
Map<String, dynamic> cuestionarioPilotoJson() => {
      'consent_text': 'Declaro que estudiantes de Ingeniería de Software…',
      'questions': {
        'autorizo': 'Leí el consentimiento y autorizo el tratamiento de mis datos personales',
        'nombre': 'Nombre completo',
        'documento': 'Número de documento',
        'nombreEnDocumento': '¿Autoriza que su nombre y cargo aparezcan en el documento?',
        'fotos': 'Fotos de la sesión',
        'firma': 'Firma',
        'sobreUsted': 'Sobre usted',
        'municipio': 'Municipio donde vive',
        'usoApps': '¿Cuánto usa aplicaciones en el celular?',
        'formaDeTrabajar': 'Su forma de trabajar hoy',
        'ayudaMinutos': 'En minutos. Deje vacío lo que no hace.',
        'minObra': 'Minutos para publicar una obra',
        'minEvento': 'Minutos para publicar un evento',
        'minMusico': 'Minutos para encontrar un músico',
        'minVenta': 'Minutos para vender una obra',
        'sus': 'Cuestionario SUS',
        'ayudaSus': '1 = totalmente en desacuerdo … 5 = totalmente de acuerdo.',
        'utilidad': 'Utilidad de la plataforma',
        'util': '¿La plataforma le sería útil?',
        'utilPorque': '¿Por qué le sería útil o no?',
        'usaria': '¿La usaría?',
        'usariaPorque': '¿Por qué la usaría o no?',
        'masUtil': '¿Qué fue lo más útil?',
        'masDificil': '¿Qué fue lo más difícil?',
        'comentarios': 'Comentarios y sugerencias',
      },
      'sus_items': [for (var n = 1; n <= 10; n++) 'Afirmación $n.'],
      'photos': ['Autorizo fotos sin mi cara', 'No autorizo fotos'],
      'app_usage': ['Poco', 'Medio', 'Mucho'],
      'yes_maybe_no': ['Sí', 'Tal vez', 'No'],
      'comparison': {
        'Creador': ['minObra', 'minEvento', 'minMusico', 'minVenta'],
        'Comprador': ['minMusico'],
      },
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

  /// Lo último que se mandó con [enviar].
  Map<String, dynamic>? enviado;

  /// Si está puesta, [cuestionario] falla con ella.
  DioException? fallaCuestionario;

  /// Si está puesta, solo [canjear] falla con ella (el enlace ya se usó, pero la prueba sigue).
  DioException? fallaCanjear;

  @override
  Future<({String codigo, PilotSession sesion})> canjear(String token) async {
    if (fallaCanjear != null) {
      llamadas.add('canjear $token');
      throw fallaCanjear!;
    }
    return (codigo: 'ABC234', sesion: await _responder('canjear $token'));
  }

  @override
  Future<PilotQuestionnaire> cuestionario() async {
    llamadas.add('cuestionario');
    if (fallaCuestionario != null) throw fallaCuestionario!;
    return PilotQuestionnaire.fromJson(cuestionarioPilotoJson());
  }

  @override
  Future<PilotSession> enviar(String codigo, String paso, Map<String, dynamic> datos) {
    enviado = datos;
    return _responder('$paso $codigo');
  }

  @override
  void Function() escucharRechazos(void Function() alRechazo) {
    this.alRechazo = alRechazo;
    escuchando++;
    return () => escuchando--;
  }
}

/// Un error HTTP del backend con su `detail` (o con [datos], p. ej. los errores por campo de un 400).
DioException errorPiloto(int codigo, [String? detalle, Object? datos]) {
  final opciones = RequestOptions(path: '/api/v1/pilot/X/');
  return DioException(
    requestOptions: opciones,
    response: Response(
      requestOptions: opciones,
      statusCode: codigo,
      data: datos ?? (detalle == null ? null : {'detail': detalle}),
    ),
  );
}

/// Un error sin respuesta del servidor: sin conexión.
DioException sinConexionPiloto() =>
    DioException(requestOptions: RequestOptions(path: '/api/v1/pilot/X/'), type: DioExceptionType.connectionError);
