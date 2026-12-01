import 'package:dio/dio.dart';

import '../../../core/archivos/regla_de_archivo.dart';
import '../../../core/network/api_error.dart';
import '../domain/error_afiche.dart';
import '../domain/event_model.dart';
import '../domain/event_suggestion.dart';
import 'events_service.dart';

/// Repositorio de eventos: administra lectura de agenda y publicación de eventos.
class EventsRepository {
  final EventsService _service;
  EventsRepository({EventsService? service})
      : _service = service ?? EventsService();

  Future<List<EventModel>> getEvents(
      {String? tipo, bool mostrarPasados = false}) async {
    try {
      final data =
          await _service.getEvents(tipo: tipo, mostrarPasados: mostrarPasados);
      return data
          .map((e) => EventModel.fromJson(e as Map<String, dynamic>))
          .toList();
    } on DioException catch (e) {
      throw _parseError(e);
    }
  }

  Future<EventModel> getEventDetail(String id) async {
    try {
      return EventModel.fromJson(await _service.getEventDetail(id));
    } on DioException catch (e) {
      throw _parseError(e);
    }
  }

  Future<void> registerToEvent(String id) async {
    try {
      await _service.registerToEvent(id);
    } on DioException catch (e) {
      throw _parseError(e);
    }
  }

  Future<void> unregisterFromEvent(String id) async {
    try {
      await _service.unregisterFromEvent(id);
    } on DioException catch (e) {
      throw _parseError(e);
    }
  }

  /// Pide a la IA que lea el afiche. No guarda nada: devuelve una sugerencia.
  Future<EventSuggestion> extractFromFlyer({
    required List<int> bytes,
    required String filename,
  }) async {
    // Mismo formato y tope que el servidor: lo que va a rechazar no se sube
    final error = ReglaDeArchivo.errorDe(bytes, const [ReglaDeArchivo.afiche]);
    if (error != null) throw ErrorAfiche(error);
    try {
      return EventSuggestion.fromJson(
          await _service.extractFromFlyer(bytes: bytes, filename: filename));
    } on DioException catch (e) {
      throw ErrorAfiche(_parseError(e));
    }
  }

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
    try {
      return EventModel.fromJson(await _service.publishEvent(
        nombre: nombre,
        tipo: tipo,
        fecha: fecha,
        lugar: lugar,
        descripcion: descripcion,
        imageUrl: imageUrl,
        ticketUrl: ticketUrl,
        artistasRelacionados: artistasRelacionados,
        isPublished: isPublished,
        duracion: duracion,
        flyerBytes: flyerBytes,
        flyerNombre: flyerNombre,
      ));
    } on DioException catch (e) {
      throw _parseError(e);
    }
  }

  /// Guarda los cambios de un evento propio. [cambios] trae solo los campos que cambiaron.
  Future<EventModel> updateEvent(
    String id,
    Map<String, String> cambios, {
    List<int>? flyerBytes,
    String? flyerNombre,
  }) async {
    try {
      return EventModel.fromJson(await _service.updateEvent(id, cambios,
          flyerBytes: flyerBytes, flyerNombre: flyerNombre));
    } on DioException catch (e) {
      throw _errorDeCambio(e);
    }
  }

  Future<void> deleteEvent(String id) async {
    try {
      await _service.deleteEvent(id);
    } on DioException catch (e) {
      throw _errorDeCambio(e);
    }
  }

  /// Al editar o borrar, el 403 viene del servidor (por ejemplo, el evento no es tuyo): se muestra su mensaje.
  String _errorDeCambio(DioException e) => ApiError.message(e, byStatus: const {
        401: 'Inicia sesión para continuar.',
        404: 'Este evento ya no existe.',
      });

  String _parseError(DioException e) => ApiError.message(e, byStatus: const {
        401: 'Inicia sesión para continuar.',
        403: 'Solo artistas y gestores culturales pueden publicar eventos.',
      });
}
