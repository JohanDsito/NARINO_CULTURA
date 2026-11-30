import 'package:dio/dio.dart';

import '../../../core/constants/api_constants.dart';
import '../../../core/network/api_client.dart';
import '../../../core/network/paginado.dart';

class EventsService {
  Dio get _dio => ApiClient.instance.dio;

  Future<List<dynamic>> getEvents({
    String? tipo,
    bool mostrarPasados = true,
  }) async {
    // Sin page_size el backend devuelve solo la primera página (el
    // calendario quedaba incompleto).
    final params = <String, dynamic>{'page_size': 100, 'ordering': 'start_date'};
    if (tipo != null) params['event_type'] = tipo.toUpperCase();
    // El backend devuelve todos los eventos publicados; el filtrado de pasados
    // se aplica en el cliente con EventModel.esPasado.
    final r = await _dio.get(ApiConstants.events, queryParameters: params);
    final raw = resultadosDe(r.data);
    if (mostrarPasados) return raw;
    final now = DateTime.now();
    return raw.where((e) {
      final m = e as Map<String, dynamic>;
      final fin = DateTime.tryParse(m['end_date']?.toString() ?? '') ??
          DateTime.tryParse(m['start_date']?.toString() ?? '');
      return fin != null && !fin.isBefore(now);
    }).toList();
  }

  Future<Map<String, dynamic>> getEventDetail(String id) async {
    final r =
        await _dio.get(ApiConstants.eventDetail.replaceFirst('{id}', id));
    return r.data as Map<String, dynamic>;
  }

  Future<void> registerToEvent(String id) async {
    await _dio.post(ApiConstants.eventRegister.replaceFirst('{id}', id));
  }

  /// Cancela la inscripción (`DELETE /events/{id}/register/`).
  Future<void> unregisterFromEvent(String id) async {
    await _dio.delete(ApiConstants.eventRegister.replaceFirst('{id}', id));
  }

  /// `POST events/extract-from-flyer/` con el afiche como archivo (`flyer`).
  /// La IA puede tardar: se da más tiempo que en una consulta normal.
  Future<Map<String, dynamic>> extractFromFlyer({
    required List<int> bytes,
    required String filename,
  }) async {
    final r = await _dio.post(
      ApiConstants.eventExtractFromFlyer,
      data: FormData.fromMap(
          {'flyer': MultipartFile.fromBytes(bytes, filename: filename)}),
      options: Options(
        contentType: 'multipart/form-data',
        sendTimeout: const Duration(seconds: 60),
        receiveTimeout: const Duration(seconds: 60),
      ),
    );
    return (r.data as Map).cast<String, dynamic>();
  }

  /// `PATCH events/{id}/` con solo los campos que cambiaron. Con la foto de un afiche nuevo va en multipart, con
  /// la foto en `flyer`.
  Future<Map<String, dynamic>> updateEvent(
    String id,
    Map<String, String> cambios, {
    List<int>? flyerBytes,
    String? flyerNombre,
  }) async {
    final conFoto = flyerBytes != null && flyerBytes.isNotEmpty;
    final r = await _dio.patch(
      ApiConstants.eventDetail.replaceFirst('{id}', id),
      data: conFoto
          ? FormData.fromMap({
              ...cambios,
              'flyer': MultipartFile.fromBytes(flyerBytes,
                  filename: flyerNombre ?? 'afiche.jpg'),
            })
          : cambios,
      options: conFoto
          ? Options(
              contentType: 'multipart/form-data',
              sendTimeout: const Duration(seconds: 60),
            )
          : null,
    );
    return r.data as Map<String, dynamic>;
  }

  /// `DELETE events/{id}/`.
  Future<void> deleteEvent(String id) async {
    await _dio.delete(ApiConstants.eventDetail.replaceFirst('{id}', id));
  }

  Future<Map<String, dynamic>> publishEvent({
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
    // Mapear parámetros mobile → campos exactos del backend
    final startDate = DateTime.tryParse(fecha) ?? DateTime.now();
    final endDate = startDate.add(duracion);

    // Backend acepta solo los tipos definidos en Event.Type
    const validTypes = {
      'CONCIERTO', 'EXPOSICION', 'TALLER', 'FERIA', 'ESPECTACULO', 'OTRO',
    };
    final eventType = tipo.toUpperCase();
    final safeType = validTypes.contains(eventType) ? eventType : 'OTRO';

    final campos = <String, dynamic>{
        'title': nombre,
        'event_type': safeType,
        'start_date': startDate.toUtc().toIso8601String(),
        'end_date': endDate.toUtc().toIso8601String(),
        'location': lugar,
        if (descripcion != null && descripcion.isNotEmpty)
          'description': descripcion,
        if (imageUrl != null && imageUrl.isNotEmpty) 'image_url': imageUrl,
        if (ticketUrl != null && ticketUrl.isNotEmpty) 'ticket_url': ticketUrl,
        'is_published': isPublished,
    };
    // Con la foto del afiche va como archivo (multipart) en `flyer`: el backend la guarda en Event.flyer y la
    // entrega como image_url. Sin foto, el cuerpo es JSON como siempre.
    final conFoto = flyerBytes != null && flyerBytes.isNotEmpty;
    final r = await _dio.post(
      ApiConstants.events,
      data: conFoto
          ? FormData.fromMap({
              ...campos,
              'flyer': MultipartFile.fromBytes(flyerBytes,
                  filename: flyerNombre ?? 'afiche.jpg'),
            })
          : campos,
      options: conFoto
          ? Options(
              contentType: 'multipart/form-data',
              sendTimeout: const Duration(seconds: 60),
            )
          : null,
    );
    return r.data as Map<String, dynamic>;
  }
}
