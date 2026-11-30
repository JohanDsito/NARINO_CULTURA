import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Descarta las asignaciones a `state` que llegan cuando el notifier ya se
/// desechó.
///
/// Pasa cuando una petición termina después de que el provider se invalida
/// (al cerrar sesión se invalida todo el estado de la persona) o se desecha
/// (al salir de la pantalla): sin esto, `state = …` después del `await`
/// lanzaba «Tried to use … after `dispose` was called». Nadie escucha ya ese
/// estado, así que se ignora.
mixin SinEstadoTrasDesechar<T> on StateNotifier<T> {
  @override
  set state(T value) {
    if (!mounted) return;
    super.state = value;
  }
}
