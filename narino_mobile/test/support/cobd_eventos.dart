import 'package:narino_cultura/features/events/data/events_repository.dart';
import 'package:narino_cultura/features/events/domain/event_model.dart';
import 'package:narino_cultura/features/events/domain/event_suggestion.dart';

/// Evento de prueba con valores razonables; cualquier campo se puede cambiar.
EventModel cobdEvento({
  String id = '1',
  String nombre = 'Feria del Barniz',
  String tipo = 'feria',
  DateTime? fecha,
  DateTime? fechaFin,
  String lugar = 'Plaza del Carnaval, Pasto',
  String? descripcion,
  String? flyerUrl,
  List<String> artistas = const [],
  bool destacado = false,
  bool pasado = false,
  bool suscrito = false,
  double? latitud,
  double? longitud,
  bool publicado = true,
  String? ticketUrl,
  String? organizadorId,
  OrganizadorEvento? organizador,
}) =>
    EventModel(
      id: id,
      nombre: nombre,
      tipo: tipo,
      fecha: fecha ?? DateTime.now().add(const Duration(days: 3)),
      fechaFin: fechaFin,
      lugar: lugar,
      descripcion: descripcion,
      flyerUrl: flyerUrl,
      artistasRelacionados: artistas,
      esDestacado: destacado,
      esPasado: pasado,
      estaSuscrito: suscrito,
      latitud: latitud,
      longitud: longitud,
      publicado: publicado,
      ticketUrl: ticketUrl,
      organizadorId: organizadorId,
      organizador: organizador,
    );

/// Repositorio de eventos controlado por el test: devuelve [eventos] o lanza
/// [error], y registra cada llamada.
class CobdRepoEventos extends EventsRepository {
  CobdRepoEventos({this.eventos = const [], this.error, this.detalle});

  List<EventModel> eventos;
  Object? error;
  EventModel? detalle;

  /// Error con que fallan inscribir/cancelar (null = funcionan).
  Object? errorInscripcion;
  Object? errorCancelacion;

  /// Si no es null, inscribir/cancelar/publicar esperan a que se complete.
  Future<void>? puertaInscripcion;

  /// Si no es null, getEvents espera a que se complete.
  Future<void>? puerta;

  final List<({String? tipo, bool pasados})> consultas = [];
  final List<String> inscripciones = [];
  final List<String> cancelaciones = [];
  final List<Map<String, Object?>> publicados = [];

  /// Error con que fallan editar/borrar (null = funcionan).
  Object? errorCambio;
  final List<({String id, Map<String, String> cambios, int? flyerBytes, String? flyerNombre})> ediciones = [];
  final List<String> borrados = [];

  /// Lo que "lee" la IA del afiche; si es null, `extractFromFlyer` lanza [errorAfiche].
  EventSuggestion? sugerencia;
  Object? errorAfiche;

  /// Si no es null, `extractFromFlyer` espera a que se complete.
  Future<void>? puertaAfiche;
  final List<({int bytes, String nombre})> afiches = [];

  @override
  Future<List<EventModel>> getEvents(
      {String? tipo, bool mostrarPasados = false}) async {
    consultas.add((tipo: tipo, pasados: mostrarPasados));
    if (puerta != null) await puerta;
    if (error != null) throw error!;
    return eventos;
  }

  @override
  Future<EventModel> getEventDetail(String id) async {
    if (error != null) throw error!;
    return detalle ?? eventos.firstWhere((e) => e.id == id);
  }

  @override
  Future<void> registerToEvent(String id) async {
    if (puertaInscripcion != null) await puertaInscripcion;
    if (errorInscripcion != null) throw errorInscripcion!;
    inscripciones.add(id);
  }

  @override
  Future<void> unregisterFromEvent(String id) async {
    if (puertaInscripcion != null) await puertaInscripcion;
    if (errorCancelacion != null) throw errorCancelacion!;
    cancelaciones.add(id);
  }

  @override
  Future<EventSuggestion> extractFromFlyer({
    required List<int> bytes,
    required String filename,
  }) async {
    afiches.add((bytes: bytes.length, nombre: filename));
    if (puertaAfiche != null) await puertaAfiche;
    if (errorAfiche != null) throw errorAfiche!;
    return sugerencia!;
  }

  @override
  Future<EventModel> updateEvent(
    String id,
    Map<String, String> cambios, {
    List<int>? flyerBytes,
    String? flyerNombre,
  }) async {
    if (puertaInscripcion != null) await puertaInscripcion;
    if (errorCambio != null) throw errorCambio!;
    ediciones.add((
      id: id,
      cambios: cambios,
      flyerBytes: flyerBytes?.length,
      flyerNombre: flyerNombre,
    ));
    return cobdEvento(id: id, nombre: cambios['title'] ?? 'Editado');
  }

  @override
  Future<void> deleteEvent(String id) async {
    if (puertaInscripcion != null) await puertaInscripcion;
    if (errorCambio != null) throw errorCambio!;
    borrados.add(id);
  }

  @override
  Future<EventModel> publishEvent({
    required String nombre,
    required String tipo,
    required String fecha,
    required String lugar,
    String? descripcion,
    String? imageUrl,
    String? ticketUrl,
    List<String>? artistasRelacionados,
    bool isPublished = false,
    Duration duracion = const Duration(hours: 2),
    List<int>? flyerBytes,
    String? flyerNombre,
  }) async {
    if (puertaInscripcion != null) await puertaInscripcion;
    if (error != null) throw error!;
    publicados.add({
      'nombre': nombre,
      'tipo': tipo,
      'fecha': fecha,
      'lugar': lugar,
      'descripcion': descripcion,
      'imageUrl': imageUrl,
      'ticketUrl': ticketUrl,
      'isPublished': isPublished,
      'duracion': duracion,
      'flyerBytes': flyerBytes?.length,
      'flyerNombre': flyerNombre,
    });
    return cobdEvento(id: 'nuevo', nombre: nombre, tipo: tipo, lugar: lugar);
  }
}
