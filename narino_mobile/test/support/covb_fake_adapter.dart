// Adaptador HTTP en memoria para probar servicios que usan `ApiClient.instance`.
import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';

/// Respuesta simulada: código HTTP y cuerpo (se codifica como JSON).
typedef CovbRespuesta = ({int status, Object? data});

class CovbFakeAdapter implements HttpClientAdapter {
  CovbFakeAdapter(this.handler);

  /// Decide la respuesta según la petición recibida.
  final CovbRespuesta Function(RequestOptions options) handler;

  /// Peticiones recibidas, en orden.
  final List<RequestOptions> pedidas = [];

  @override
  void close({bool force = false}) {}

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    pedidas.add(options);
    final r = handler(options);
    return ResponseBody.fromString(
      r.data == null ? '' : jsonEncode(r.data),
      r.status,
      headers: {
        Headers.contentTypeHeader: [Headers.jsonContentType],
      },
    );
  }
}
