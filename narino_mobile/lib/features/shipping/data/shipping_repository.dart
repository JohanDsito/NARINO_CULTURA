import 'package:dio/dio.dart';

import '../../../core/network/api_error.dart';
import '../../marketplace/domain/order_model.dart';
import '../domain/cotizacion_model.dart';
import '../domain/direccion_model.dart';
import '../domain/divipola_model.dart';
import '../domain/envio_model.dart';
import 'shipping_service.dart';

/// El total cambió desde la cotización (409): el servidor dice el nuevo y no cobra nada hasta que la persona lo vea.
class TotalCambiado implements Exception {
  const TotalCambiado(this.total);

  /// En centavos.
  final int total;

  @override
  String toString() => 'El total cambió a ${copDe(total)}.';
}

/// Lanza [TotalCambiado] si [e] es el 409 del checkout o de la entrega con el total nuevo.
void lanzarSiCambioElTotal(DioException e) {
  final datos = e.response?.data;
  if (e.response?.statusCode == 409 && datos is Map && datos['total'] is String) {
    throw TotalCambiado(centavos(datos['total']));
  }
}

/// La entrega de las compras: convierte las respuestas en modelos y los errores en mensajes para la persona.
class ShippingRepository {
  ShippingRepository({ShippingService? service}) : _service = service ?? ShippingService();

  final ShippingService _service;

  Future<T> _llamar<T>(Future<T> Function() llamada) async {
    try {
      return await llamada();
    } on DioException catch (e) {
      lanzarSiCambioElTotal(e);
      throw ApiError.message(e, byStatus: const {401: 'Inicia sesión para continuar.'});
    }
  }

  Future<DivipolaModel> getDivipola() => _llamar(() async => DivipolaModel.fromJson(await _service.getDivipola()));

  Future<List<DireccionModel>> getDirecciones() => _llamar(() async => [
        for (final d in (await _service.getAddresses()).cast<Map<String, dynamic>>()) DireccionModel.fromJson(d),
      ]);

  /// Crea la dirección, o la cambia si ya tiene `id`.
  Future<DireccionModel> guardarDireccion(DireccionModel d) => _llamar(() async => DireccionModel.fromJson(
      d.id.isEmpty ? await _service.createAddress(d.toJson()) : await _service.updateAddress(d.id, d.toJson())));

  Future<void> hacerPrincipal(String id) => _llamar(() => _service.updateAddress(id, {'is_default': true}));

  Future<void> borrarDireccion(String id) => _llamar(() => _service.deleteAddress(id));

  Future<CotizacionModel> cotizarCarrito(String? direccionId) =>
      _llamar(() async => CotizacionModel.fromJson(await _service.quoteCart(direccionId)));

  Future<CotizacionModel> cotizarOrden(String orderId, String? direccionId) =>
      _llamar(() async => CotizacionModel.fromJson(await _service.quoteOrder(orderId, direccionId)));

  /// Fija la entrega de una orden por pagar (subasta ganada o compra de antes de la 1.15.0) con el total que vio la
  /// persona. Lanza [TotalCambiado] si cambió.
  Future<OrderModel> fijarEntrega(
    String orderId, {
    required String? direccionId,
    required List<Map<String, String>> entregas,
    required int total,
  }) =>
      _llamar(() async => OrderModel.fromJson(await _service.setOrderDelivery(orderId, {
            'address_id': direccionId,
            'deliveries': entregas,
            'expected_total': decimalDe(total),
          })));

  /// «Recibí mi obra».
  Future<EnvioModel> recibiMiObra(String envioId) =>
      _llamar(() async => EnvioModel.fromJson(await _service.confirmReceived(envioId)));
}
