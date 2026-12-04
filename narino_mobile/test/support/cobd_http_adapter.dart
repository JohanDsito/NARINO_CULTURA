import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';

import 'cobd_respuesta.dart';

export 'cobd_respuesta.dart';

/// Adaptador HTTP falso para el Dio compartido de la app (`ApiClient`).
///
/// Responde según `"MÉTODO /ruta"` (sin query) y guarda cada petición en
/// [peticiones]. Una ruta sin registrar responde 404, como el backend real.
class CobdHttpAdapter implements HttpClientAdapter {
  final Map<String, CobdRespuesta Function(RequestOptions)> _rutas = {};

  /// Peticiones recibidas, en orden.
  final List<RequestOptions> peticiones = [];

  /// Si no es null, toda respuesta espera a que se complete.
  Future<void>? puerta;

  /// Registra una respuesta fija.
  void on(String metodo, String ruta, {int status = 200, Object? body}) {
    _rutas['${metodo.toUpperCase()} $ruta'] =
        (_) => CobdRespuesta(status, body);
  }

  /// Registra una respuesta calculada (o lanza un [DioException]).
  void onCall(String metodo, String ruta,
      CobdRespuesta Function(RequestOptions o) handler) {
    _rutas['${metodo.toUpperCase()} $ruta'] = handler;
  }

  /// Peticiones hechas a `"MÉTODO ruta"`.
  List<RequestOptions> de(String metodo, String ruta) => peticiones
      .where((o) => o.method == metodo.toUpperCase() && o.path == ruta)
      .toList();

  @override
  Future<ResponseBody> fetch(RequestOptions options,
      Stream<Uint8List>? requestStream, Future<void>? cancelFuture) async {
    peticiones.add(options);
    if (puerta != null) await puerta;
    final h = _rutas['${options.method} ${options.path}'];
    final r = h == null
        ? const CobdRespuesta(404, {'detail': 'No encontrado.'})
        : h(options);
    return ResponseBody.fromString(
      jsonEncode(r.body),
      r.status,
      headers: {
        Headers.contentTypeHeader: [Headers.jsonContentType],
      },
    );
  }

  @override
  void close({bool force = false}) {}
}
