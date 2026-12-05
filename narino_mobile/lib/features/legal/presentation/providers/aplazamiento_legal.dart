import 'package:flutter_riverpod/flutter_riverpod.dart';

/// V-0037 (G): «Ahora no» en «Actualizamos los términos y la política». Mientras está aplazada, la pantalla no se abre
/// sola al entrar; sí cuando una acción la necesita. Se reanuda al cerrar sesión.
class AplazamientoLegal extends StateNotifier<bool> {
  AplazamientoLegal() : super(false);

  void aplazar() => state = true;

  void reanudar() => state = false;
}
