import 'dart:io';

import 'package:dio/dio.dart';

import '../../features/legal/domain/textos_legales.dart';

/// Traduce los errores de red y HTTP a mensajes para el usuario.
///
/// Reglas comunes a toda la app:
/// - distingue "tiempo agotado" de "sin conexión";
/// - un 5xx nunca muestra lo que mandó el servidor (podría ser HTML o un traceback);
/// - del cuerpo solo se toman mensajes de DRF (`detail`, `non_field_errors`, campos),
///   nunca un texto crudo.
abstract final class ApiError {
  static const sinConexion =
      'Sin conexión con el servidor. Revisa tu internet e intenta de nuevo.';
  static const tiempoAgotado =
      'El servidor tardó demasiado en responder. Revisa tu conexión e intenta de nuevo.';
  static const errorServidor =
      'El servidor tuvo un problema. Intenta de nuevo en unos minutos.';
  static const sesionExpirada = 'Tu sesión expiró. Inicia sesión de nuevo.';
  static const sinPermiso = 'No tienes permiso para realizar esta acción.';
  static const noEncontrado = 'No encontramos lo que buscabas.';
  static const demasiadosIntentos =
      'Hiciste demasiados intentos. Espera unos minutos e intenta de nuevo.';
  static const inesperado = 'Ocurrió un error inesperado. Intenta de nuevo.';
  /// MO-SEG-03: el certificado del servidor no es de confianza (p. ej., una red pública que intercepta el tráfico).
  /// La app no se conecta, y lo dice sin detalles técnicos.
  static const conexionNoSegura =
      'No pudimos conectarnos de forma segura. Si estás en una red pública, '
      'prueba con otra red o con tus datos móviles.';

  /// Mensajes más largos que esto no se muestran: no son mensajes para personas.
  static const _maxLength = 200;

  /// `true` si el error es de red (sin respuesta del servidor).
  static bool isNetwork(DioException e) => switch (e.type) {
        DioExceptionType.connectionTimeout ||
        DioExceptionType.sendTimeout ||
        DioExceptionType.receiveTimeout ||
        DioExceptionType.connectionError =>
          true,
        _ => false,
      };

  /// Mensaje para [e]. [byStatus] permite textos propios por código HTTP
  /// (p. ej. `{404: 'Obra no encontrada.'}`) y tiene prioridad sobre los genéricos.
  static String message(
    DioException e, {
    Map<int, String> byStatus = const {},
    String fallback = inesperado,
  }) {
    switch (e.type) {
      case DioExceptionType.connectionTimeout:
      case DioExceptionType.sendTimeout:
      case DioExceptionType.receiveTimeout:
        return tiempoAgotado;
      case DioExceptionType.connectionError:
        return sinConexion;
      case DioExceptionType.badCertificate:
        return conexionNoSegura;
      // Sin validador propio, Dio entrega el fallo del TLS (HandshakeException) como `unknown`.
      case DioExceptionType.unknown when e.error is TlsException:
        return conexionNoSegura;
      default:
        break;
    }

    // V-0037 (G): la app ya abrió «Actualizamos los términos y la política»; el texto es el propio
    if (_porAceptar(e.response?.data)) return kAceptaParaContinuar;
    final code = e.response?.statusCode;
    if (code != null && byStatus.containsKey(code)) return byStatus[code]!;
    if (code != null && code >= 500) return errorServidor;

    switch (code) {
      case 401:
        return sesionExpirada;
      case 403:
        return extractMessage(e.response?.data) ?? sinPermiso;
      case 404:
        return noEncontrado;
      case 429:
        return demasiadosIntentos;
    }
    return extractMessage(e.response?.data) ?? fallback;
  }

  static bool _porAceptar(Object? data) => data is Map && data['code'] == kCodigoPorAceptar;

  static String? _clean(Object? value) {
    final text = value?.toString().trim();
    if (text == null || text.isEmpty || text.length > _maxLength) return null;
    return text;
  }

  static String? _first(Object? value) {
    if (value is List && value.isNotEmpty) return _clean(value.first);
    if (value is String) return _clean(value);
    return null;
  }

  /// Mensaje que el servidor asocia al campo [campo] (`{"campo": ["mensaje"]}`), o `null`.
  static String? fieldMessage(Object? data, String campo) =>
      data is Map ? _first(data[campo]) : null;

  /// Mensajes de los campos de [data] que NO están en [campos] (p. ej. los que el
  /// formulario no muestra: `non_field_errors`, `detail`, `role`...), unidos por
  /// un espacio; `null` si no hay ninguno.
  static String? messagesOutside(Object? data, Set<String> campos) {
    if (data is! Map) return null;
    final partes = [
      for (final e in data.entries)
        if (!campos.contains(e.key)) _first(e.value),
    ].whereType<String>().toList();
    return partes.isEmpty ? null : partes.join(' ');
  }

  /// Primer mensaje legible de una respuesta de error de DRF, o `null`.
  static String? extractMessage(Object? data) {
    if (data is! Map) return null;
    if (_porAceptar(data)) return kAceptaParaContinuar;

    return _first(data['detail']) ??
        _first(data['non_field_errors']) ??
        data.values.map(_first).firstWhere((m) => m != null, orElse: () => null);
  }
}
