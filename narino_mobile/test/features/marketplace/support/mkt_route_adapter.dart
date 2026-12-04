import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';

/// Respuesta simulada: código HTTP y cuerpo (se codifica como JSON).
typedef MktReply = (int status, Object? body);

/// Doble de [HttpClientAdapter] para probar los servicios de la tienda sin red.
///
/// Se registra un manejador por `MÉTODO /ruta`; lo no registrado responde 404.
/// Guarda cada petición recibida para poder verificar parámetros y cuerpos.
class MktRouteAdapter implements HttpClientAdapter {
  final Map<String, MktReply Function(RequestOptions)> _routes = {};

  /// Peticiones recibidas, en orden.
  final List<RequestOptions> requests = [];

  void on(String method, String path, MktReply Function(RequestOptions) h) =>
      _routes['$method $path'] = h;

  /// Atajo: siempre responde [status] con [body].
  void reply(String method, String path, int status, [Object? body]) =>
      on(method, path, (_) => (status, body));

  @override
  void close({bool force = false}) {}

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    requests.add(options);
    final handler = _routes['${options.method} ${options.uri.path}'];
    final (status, body) = handler?.call(options) ?? (404, {'detail': 'x'});
    return ResponseBody.fromString(
      body == null ? '' : jsonEncode(body),
      status,
      headers: {
        Headers.contentTypeHeader: [Headers.jsonContentType],
      },
    );
  }
}
