import 'package:dio/dio.dart';

import '../domain/textos_legales.dart';
import 'aviso_por_aceptar.dart';

/// V-0037 (G): un 400 con `code: legal_pending` (comprar, pujar o vender sin las versiones vigentes aceptadas) avisa
/// a la app para que pida aceptarlas. El error sigue su camino: la pantalla que lo recibió lo maneja como siempre.
class AceptacionLegalInterceptor extends Interceptor {
  @override
  void onError(DioException err, ErrorInterceptorHandler handler) {
    final datos = err.response?.data;
    if (err.response?.statusCode == 400 && datos is Map && datos['code'] == kCodigoPorAceptar) {
      avisoPorAceptar.value++;
    }
    handler.next(err);
  }
}
