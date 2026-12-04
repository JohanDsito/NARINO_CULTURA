import 'package:dio/dio.dart';

/// Cuenta como error de la tarea cada dato que la plataforma rechaza (protocolo 7.1: «mensaje de error de la
/// aplicación, dato rechazado»). Las llamadas de la propia prueba no cuentan.
class PilotErrorInterceptor extends Interceptor {
  PilotErrorInterceptor(this.alRechazo);

  final void Function() alRechazo;

  static const rechazos = {400, 403, 409, 422};

  @override
  void onError(DioException err, ErrorInterceptorHandler handler) {
    final codigo = err.response?.statusCode;
    if (rechazos.contains(codigo) && !err.requestOptions.path.contains('/api/v1/pilot/')) alRechazo();
    handler.next(err);
  }
}
