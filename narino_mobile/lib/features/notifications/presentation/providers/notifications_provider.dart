import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/notifications_service.dart';
import '../../domain/notification_model.dart';
import '../../../../core/providers/sin_estado_tras_desechar.dart';

final notificationsServiceProvider = Provider<NotificationsService>((ref) {
  return NotificationsService();
});

final notificationsProvider = StateNotifierProvider<NotificationsNotifier,
    AsyncValue<List<NotificationModel>>>((ref) {
  return NotificationsNotifier(
    ref.read(notificationsServiceProvider),
    // El contador se pide otra vez cuando el servidor tiene algo nuevo: la bandeja cargada o una lectura ya guardada.
    // Si se pidiera con el cambio optimista, llegaría antes que la lectura y la campana quedaría con una de más (V-0032)
    alCambiarEnServidor: () => ref.invalidate(unreadNotificationsCountProvider),
  );
});

final unreadNotificationsCountProvider = FutureProvider<int>((ref) async {
  // Lo vuelve a pedir la bandeja (`alCambiarEnServidor`) cada vez que el servidor tiene algo nuevo
  final service = ref.read(notificationsServiceProvider);
  try {
    return await service.unreadCount();
  } catch (_) {
    return 0;
  }
});

class NotificationsNotifier
    extends StateNotifier<AsyncValue<List<NotificationModel>>>
    with SinEstadoTrasDesechar<AsyncValue<List<NotificationModel>>> {
  /// No carga al crearse: la pantalla pide la bandeja al abrirse. Al cerrar sesión el proveedor se reinicia y el
  /// contador lo vuelve a crear en el acto; si cargara aquí, lo haría sin sesión y guardaría ese error para la
  /// siguiente persona que entre (visto en el celular: «Tu sesión expiró» recién iniciada la sesión).
  NotificationsNotifier(this._service, {this.alCambiarEnServidor}) : super(const AsyncValue.loading());

  final NotificationsService _service;

  /// Cuando el servidor tiene algo nuevo: se cargó la bandeja o confirmó una lectura.
  final void Function()? alCambiarEnServidor;

  Future<void> load() async {
    state = const AsyncValue.loading();
    try {
      final raw = await _service.list();
      final items = raw
          .whereType<Map>()
          .map((e) => NotificationModel.fromJson(Map<String, dynamic>.from(e)))
          .toList();
      state = AsyncValue.data(items);
      alCambiarEnServidor?.call();
    } on DioException catch (e, st) {
      state = AsyncValue.error(_parseDioError(e), st);
    } catch (e, st) {
      state = AsyncValue.error(e, st);
    }
  }

  /// Marca una notificación como leída de forma optimista; si el servidor
  /// falla se recarga la bandeja para no dejar un estado falso.
  Future<void> markRead(String id) async {
    final current = state.valueOrNull ?? const <NotificationModel>[];
    final target = current.where((n) => n.id == id).firstOrNull;
    if (id.isEmpty || target == null || target.leida) return;
    state = AsyncValue.data([
      for (final n in current) n.id == id ? n.copyWith(leida: true) : n,
    ]);
    try {
      await _service.markRead(id);
    } catch (_) {
      await load();
      return;
    }
    alCambiarEnServidor?.call();
  }

  Future<void> readAll() async {
    final current = state.valueOrNull ?? const <NotificationModel>[];
    state = AsyncValue.data([for (final n in current) n.copyWith(leida: true)]);
    try {
      await _service.readAll();
    } catch (_) {
      await load();
      return;
    }
    alCambiarEnServidor?.call();
  }

  String _parseDioError(DioException e) {
    if (e.type == DioExceptionType.connectionTimeout ||
        e.type == DioExceptionType.receiveTimeout ||
        e.type == DioExceptionType.connectionError) {
      return 'No se pudo conectar al servidor.';
    }
    final code = e.response?.statusCode;
    final body = e.response?.data;
    if (code == 401) return 'Tu sesión expiró. Inicia sesión nuevamente.';
    if (code == 403) return 'No tienes permiso para realizar esta acción.';
    if (code == 404) return 'Recurso no encontrado.';

    final extracted = _extractMessage(body);
    if (extracted != null && extracted.isNotEmpty) return extracted;
    return 'Error inesperado. Intenta de nuevo.';
  }

  String? _extractMessage(Object? data) {
    if (data is Map) {
      final detail = data['detail']?.toString();
      if (detail != null && detail.isNotEmpty) return detail;
      for (final entry in data.entries) {
        final value = entry.value;
        if (value is List && value.isNotEmpty) {
          final msg = value.first?.toString();
          if (msg != null && msg.isNotEmpty) return msg;
        }
      }
    }
    if (data is String && data.isNotEmpty) return data;
    return null;
  }
}

