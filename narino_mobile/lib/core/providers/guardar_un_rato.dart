import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Cuánto se guardan las listas de las pestañas (inicio, tienda) después de salir de ellas.
const kGuardarListas = Duration(minutes: 5);

extension GuardarUnRato on Ref {
  /// Conserva el resultado un rato después de salir de la pantalla: al volver a la pestaña se ve al instante, en vez
  /// de esperar otra vez al servidor. La pantalla lo actualiza en segundo plano al volver.
  void guardarPor(Duration duracion) {
    final enlace = keepAlive();
    final reloj = Timer(duracion, enlace.close);
    onDispose(reloj.cancel);
  }
}
