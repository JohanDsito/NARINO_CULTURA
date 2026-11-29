import 'package:flutter/material.dart';

import 'core/network/api_client.dart';
import 'core/network/raiz_confianza.dart';

/// Prepara lo que la app necesita antes de dibujar la primera pantalla.
///
/// [instalarRaiz] se inyecta para poder probar qué pasa si falla.
Future<void> prepararArranque({
  Future<void> Function() instalarRaiz = RaizConfianza.instalar,
}) async {
  WidgetsFlutterBinding.ensureInitialized();
  try {
    await instalarRaiz(); // ISRG Root X1 para Android < 7.1.1
  } catch (e) {
    // Si falla, la app arranca igual: solo Android < 7.1.1 quedaría sin red.
    debugPrint('No se pudo instalar ISRG Root X1: $e');
  }
  ApiClient.instance.init(); // interceptor JWT activo
}
