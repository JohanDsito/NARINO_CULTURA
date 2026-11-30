import 'event_model.dart';

/// Los campos que cambiaron al editar [original], con los nombres del backend: el `PATCH` lleva solo esos, como
/// la web (#259), para no reenviar lo que la persona no tocó.
///
/// - Los textos llegan ya recortados. La descripción y el enlace de las entradas se pueden vaciar; la imagen no:
///   un enlace vacío no la cambia, igual que en la web.
/// - Las fechas van en UTC: sin zona, el backend las leería en hora de Bogotá. El fin se manda cuando cambia, por
///   el inicio o por la duración.
Map<String, String> cambiosDelEvento(
  EventModel original, {
  required String nombre,
  required String tipo,
  required String lugar,
  required String descripcion,
  required String imagenUrl,
  required String entradasUrl,
  required DateTime inicio,
  required Duration duracion,
}) {
  final finOriginal =
      original.fechaFin ?? original.fecha.add(const Duration(hours: 2));
  final fin = inicio.add(duracion);
  return {
    if (nombre != original.nombre.trim()) 'title': nombre,
    if (tipo != original.tipo) 'event_type': tipo.toUpperCase(),
    if (lugar != original.lugar.trim()) 'location': lugar,
    if (descripcion != (original.descripcion ?? '').trim())
      'description': descripcion,
    if (imagenUrl.isNotEmpty && imagenUrl != original.flyerUrl)
      'image_url': imagenUrl,
    if (entradasUrl != (original.ticketUrl ?? '')) 'ticket_url': entradasUrl,
    if (!inicio.isAtSameMomentAs(original.fecha))
      'start_date': inicio.toUtc().toIso8601String(),
    if (!fin.isAtSameMomentAs(finOriginal))
      'end_date': fin.toUtc().toIso8601String(),
  };
}

/// Duración del evento guardado: hasta su fin, o 2 horas si no tiene.
Duration duracionDe(EventModel e) =>
    e.fechaFin == null ? const Duration(hours: 2) : e.fechaFin!.difference(e.fecha);
