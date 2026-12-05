import 'package:dio/dio.dart';

import '../../../core/network/api_error.dart';
import '../../../core/utils/centavos.dart';
import '../../marketplace/domain/order_model.dart';
import '../../payouts/domain/datos_de_pago_model.dart';
import '../domain/cotizacion_model.dart';
import '../domain/direccion_model.dart';
import '../domain/divipola_model.dart';
import '../domain/envio_model.dart';
import '../domain/envios_model.dart';
import 'shipping_service.dart';
import 'total_cambiado.dart';

export 'total_cambiado.dart';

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

  /// «Marcar como enviada»: la transportadora, la guía y, si quiere, el enlace de seguimiento y la foto de la guía.
  Future<EnvioModel> marcarEnviada(
    String envioId, {
    required String transportadora,
    required String guia,
    String enlace = '',
    MultipartFile? foto,
  }) =>
      _llamar(() async => EnvioModel.fromJson(await _service.markShipped(
            envioId,
            {'carrier': transportadora, 'tracking_number': guia, 'tracking_url': enlace},
            foto: foto,
          )));

  /// Marcar como «Lista para recoger».
  Future<EnvioModel> marcarLista(String envioId) =>
      _llamar(() async => EnvioModel.fromJson(await _service.markReady(envioId)));

  /// «Confirmar entrega» con el código que el comprador muestra al recoger.
  Future<EnvioModel> confirmarConCodigo(String envioId, String codigo) =>
      _llamar(() async => EnvioModel.fromJson(await _service.confirmWithCode(envioId, codigo)));

  // «Tengo un problema» (V-0037, F, RF46): cada paso responde el envío actualizado, como lo ve quien lo dio.

  /// El comprador abre un reclamo: el motivo, qué pasó y hasta 5 fotos.
  Future<EnvioModel> abrirReclamo(
    String envioId, {
    required String motivo,
    String descripcion = '',
    List<MultipartFile> fotos = const [],
  }) =>
      _llamar(() async => EnvioModel.fromJson(
          await _service.openClaim(envioId, {'reason': motivo, 'description': descripcion}, fotos)));

  /// «Aceptar la cancelación»: el artista acepta que el comprador cancele antes del despacho.
  Future<EnvioModel> aceptarCancelacion(String reclamoId) =>
      _llamar(() async => EnvioModel.fromJson(await _service.acceptCancel(reclamoId)));

  /// La versión del artista para la administración; volver a responder la reemplaza.
  Future<EnvioModel> responderReclamo(String reclamoId, {String respuesta = '', List<MultipartFile> fotos = const []}) =>
      _llamar(() async => EnvioModel.fromJson(await _service.respondClaim(reclamoId, respuesta, fotos)));

  /// El artista escribe a dónde le devuelven la obra del retracto.
  Future<EnvioModel> darDireccionDeDevolucion(String reclamoId, String direccion) =>
      _llamar(() async => EnvioModel.fromJson(await _service.setReturnAddress(reclamoId, direccion)));

  /// «Recibí la devolución».
  Future<EnvioModel> recibiLaDevolucion(String reclamoId) =>
      _llamar(() async => EnvioModel.fromJson(await _service.confirmReturnReceived(reclamoId)));

  /// La cuenta donde el comprador recibe el reembolso por transferencia: los mismos campos de «Datos de pago».
  Future<EnvioModel> enviarCuentaDelReembolso(String reclamoId, DatosDePagoModel cuenta) =>
      _llamar(() async => EnvioModel.fromJson(await _service.sendRefundAccount(reclamoId, cuenta.toJson())));

  /// «Envíos» del artista, o `null` si todavía no los configura (el backend responde 404).
  Future<EnviosModel?> getEnvios() => _llamar(() async {
        try {
          return EnviosModel.fromJson(await _service.getMyShipping());
        } on DioException catch (e) {
          if (e.response?.statusCode == 404) return null;
          rethrow;
        }
      });

  Future<EnviosModel> guardarEnvios(EnviosModel envios) =>
      _llamar(() async => EnviosModel.fromJson(await _service.saveMyShipping(envios.toJson())));
}
