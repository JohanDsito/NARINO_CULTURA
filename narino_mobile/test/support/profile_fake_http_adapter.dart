import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';

/// Respuesta simulada: código HTTP y cuerpo (se serializa a JSON).
typedef ProfileFakeReply = ({int status, Object? data});

/// Adaptador HTTP en memoria para probar servicios que usan Dio.
///
/// Registra cada petición recibida en [requests] y responde según las rutas
/// configuradas con [on] / [onCall]. Una ruta se busca primero como
/// `METODO ruta?query` y luego como `METODO ruta`.
class ProfileFakeHttpAdapter implements HttpClientAdapter {
  final List<RequestOptions> requests = [];
  final Map<String, ProfileFakeReply Function(RequestOptions)> _routes = {};

  void on(String method, String path, {int status = 200, Object? data}) {
    _routes['$method $path'] = (_) => (status: status, data: data);
  }

  void onCall(
    String method,
    String path,
    ProfileFakeReply Function(RequestOptions) handler,
  ) {
    _routes['$method $path'] = handler;
  }

  /// Peticiones registradas para `METODO ruta`.
  List<RequestOptions> callsTo(String method, String path) => requests
      .where((r) => r.method == method && r.uri.path == path)
      .toList();

  @override
  void close({bool force = false}) {}

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    requests.add(options);
    final uri = options.uri;
    final withQuery =
        uri.hasQuery ? '${options.method} ${uri.path}?${uri.query}' : null;
    final handler = (withQuery == null ? null : _routes[withQuery]) ??
        _routes['${options.method} ${uri.path}'];
    if (handler == null) {
      throw StateError('Sin ruta para ${options.method} ${uri.path}');
    }
    final reply = handler(options);
    final body = reply.data == null ? '' : jsonEncode(reply.data);
    return ResponseBody.fromString(
      body,
      reply.status,
      headers: {
        Headers.contentTypeHeader: [Headers.jsonContentType],
      },
    );
  }
}
