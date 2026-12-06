import 'dart:async';

import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';

import '../../data/events_repository.dart';
import '../../domain/event_model.dart';
import '../../domain/events_state.dart';
import '../../../../core/providers/sin_estado_tras_desechar.dart';

final eventsRepositoryProvider =
    Provider<EventsRepository>((ref) => EventsRepository());

/// Lee los bytes de la foto elegida. Va en un provider para poder cambiarlo en las pruebas
/// (leer del disco necesita el reloj real).
final leerBytesFotoProvider = Provider<Future<Uint8List> Function(XFile)>(
    (ref) => (foto) => foto.readAsBytes());

final eventsProvider =
    StateNotifierProvider<EventsNotifier, EventsState>((ref) {
  return EventsNotifier(ref.read(eventsRepositoryProvider));
});

final eventDetailProvider =
    FutureProvider.family<EventModel, String>((ref, id) async {
  return ref.read(eventsRepositoryProvider).getEventDetail(id);
});

class EventsNotifier extends StateNotifier<EventsState>
    with SinEstadoTrasDesechar<EventsState> {
  final EventsRepository _repo;
  EventsNotifier(this._repo) : super(const EventsState());

  /// [silencioso]: actualiza sin mostrar la carga (al volver a la pestaña, con los eventos ya en pantalla).
  Future<void> loadEvents({bool silencioso = false}) async {
    if (!silencioso) {
      state = state.copyWith(status: EventsStatus.loading, clearError: true);
    }
    try {
      final events = await _repo.getEvents(
        tipo: state.tipoFiltro,
        mostrarPasados: state.mostrarPasados,
      );
      state = state.copyWith(status: EventsStatus.success, events: events);
    } catch (e) {
      // Si falla la actualización silenciosa, quedan a la vista los eventos que ya estaban
      if (silencioso) return;
      state = state.copyWith(
          status: EventsStatus.error, errorMessage: e.toString());
    }
  }

  void setTipoFiltro(String? tipo) {
    state = state.copyWith(tipoFiltro: tipo, clearFiltro: tipo == null);
    loadEvents();
  }

  void setFiltroArtista(String? artista) {
    state = state.copyWith(
        filtroArtista: artista,
        clearArtista: artista == null || artista.isEmpty);
    // El filtrado por artista se hace en el frontend sobre la lista ya cargada
    // según el prompt, pero si el repo soporta filtro por artista sería mejor.
    // Sin embargo, las instrucciones dicen "filtra eventos que tengan ese texto en su lista de artistasRelacionados"
    // lo cual implica un filtrado local si ya tenemos todos los eventos.
  }

  void setMostrarPasados(bool value) {
    if (state.mostrarPasados == value) return;
    state = state.copyWith(mostrarPasados: value);
    loadEvents();
  }

  void togglePasados() {
    state = state.copyWith(mostrarPasados: !state.mostrarPasados);
    loadEvents();
  }

  Future<bool> publishEvent({
    required String nombre,
    required String tipo,
    required String fecha,
    required String lugar,
    String? descripcion,
    String? imageUrl,
    String? ticketUrl,
    List<String>? artistas,
    bool isPublished = false,
    Duration duracion = const Duration(hours: 2),
    List<int>? flyerBytes,
    String? flyerNombre,
  }) async {
    try {
      final nuevo = await _repo.publishEvent(
        nombre: nombre,
        tipo: tipo,
        fecha: fecha,
        lugar: lugar,
        descripcion: descripcion,
        imageUrl: imageUrl,
        ticketUrl: ticketUrl,
        artistasRelacionados: artistas,
        isPublished: isPublished,
        duracion: duracion,
        flyerBytes: flyerBytes,
        flyerNombre: flyerNombre,
      );
      state = state.copyWith(events: [nuevo, ...state.events]);
      return true;
    } catch (e) {
      state = state.copyWith(errorMessage: e.toString());
      return false;
    }
  }

  /// Guarda los cambios de un evento propio y recarga la agenda en segundo plano, como la web: si cambió el tipo
  /// o la fecha, puede que ya no entre en el filtro. Si falla, deja el motivo en `errorMessage` y devuelve `false`.
  Future<bool> actualizarEvento(
    String id,
    Map<String, String> cambios, {
    List<int>? flyerBytes,
    String? flyerNombre,
  }) async {
    try {
      await _repo.updateEvent(id, cambios,
          flyerBytes: flyerBytes, flyerNombre: flyerNombre);
      unawaited(loadEvents());
      return true;
    } catch (e) {
      state = state.copyWith(errorMessage: e.toString());
      return false;
    }
  }

  /// Borra un evento propio y lo quita de la agenda. Si falla, deja el motivo en `errorMessage` y devuelve `false`.
  Future<bool> borrarEvento(String id) async {
    try {
      await _repo.deleteEvent(id);
      state = state.copyWith(
          events: [for (final e in state.events) if (e.id != id) e]);
      return true;
    } catch (e) {
      state = state.copyWith(errorMessage: e.toString());
      return false;
    }
  }
}
