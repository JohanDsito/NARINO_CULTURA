import 'package:dio/dio.dart';

import '../../../core/constants/api_constants.dart';
import '../../../core/network/api_client.dart';

/// Llamadas de la entrega de las compras (V-0037): «Mis direcciones», la cotización y la entrega de una orden.
class ShippingService {
  Dio get _dio => ApiClient.instance.dio;

  static String _con(String ruta, String id) => ruta.replaceAll('{id}', id);

  Future<Map<String, dynamic>> getDivipola() async =>
      (await _dio.get(ApiConstants.divipola)).data as Map<String, dynamic>;

  Future<List<dynamic>> getAddresses() async => (await _dio.get(ApiConstants.addresses)).data as List<dynamic>;

  Future<Map<String, dynamic>> createAddress(Map<String, dynamic> datos) async =>
      (await _dio.post(ApiConstants.addresses, data: datos)).data as Map<String, dynamic>;

  Future<Map<String, dynamic>> updateAddress(String id, Map<String, dynamic> datos) async =>
      (await _dio.patch(_con(ApiConstants.address, id), data: datos)).data as Map<String, dynamic>;

  Future<void> deleteAddress(String id) => _dio.delete(_con(ApiConstants.address, id));

  Future<Map<String, dynamic>> quoteCart(String? addressId) async =>
      (await _dio.post(ApiConstants.cartQuote, data: {'address_id': addressId})).data as Map<String, dynamic>;

  Future<Map<String, dynamic>> quoteOrder(String orderId, String? addressId) async =>
      (await _dio.post(_con(ApiConstants.orderQuote, orderId), data: {'address_id': addressId})).data
          as Map<String, dynamic>;

  Future<Map<String, dynamic>> setOrderDelivery(String orderId, Map<String, dynamic> entrega) async =>
      (await _dio.put(_con(ApiConstants.orderDelivery, orderId), data: entrega)).data as Map<String, dynamic>;

  Future<Map<String, dynamic>> confirmReceived(String shipmentId) async =>
      (await _dio.post(_con(ApiConstants.shipmentReceived, shipmentId))).data as Map<String, dynamic>;

  /// «Marcar como enviada»; con la foto del comprobante va en multipart.
  Future<Map<String, dynamic>> markShipped(String shipmentId, Map<String, dynamic> datos, {MultipartFile? foto}) async =>
      (await _dio.post(_con(ApiConstants.shipmentShip, shipmentId),
              data: foto == null ? datos : FormData.fromMap({...datos, 'proof_image': foto})))
          .data as Map<String, dynamic>;

  Future<Map<String, dynamic>> markReady(String shipmentId) async =>
      (await _dio.post(_con(ApiConstants.shipmentReady, shipmentId))).data as Map<String, dynamic>;

  Future<Map<String, dynamic>> confirmWithCode(String shipmentId, String code) async =>
      (await _dio.post(_con(ApiConstants.shipmentDeliver, shipmentId), data: {'code': code})).data
          as Map<String, dynamic>;

  /// Arma el multipart de un reclamo o de la versión del artista: cada foto va como `photos`.
  static FormData _conFotos(Map<String, dynamic> datos, List<MultipartFile> fotos) =>
      FormData.fromMap(datos)..files.addAll([for (final f in fotos) MapEntry('photos', f)]);

  /// «Tengo un problema»: el motivo, qué pasó y hasta 5 fotos, en multipart.
  Future<Map<String, dynamic>> openClaim(String shipmentId, Map<String, dynamic> datos, List<MultipartFile> fotos) async =>
      (await _dio.post(_con(ApiConstants.shipmentClaim, shipmentId), data: _conFotos(datos, fotos))).data
          as Map<String, dynamic>;

  Future<Map<String, dynamic>> acceptCancel(String claimId) async =>
      (await _dio.post(_con(ApiConstants.claimAcceptCancel, claimId))).data as Map<String, dynamic>;

  /// La versión del artista: texto, hasta 3 fotos o los dos, en multipart.
  Future<Map<String, dynamic>> respondClaim(String claimId, String response, List<MultipartFile> fotos) async =>
      (await _dio.post(_con(ApiConstants.claimArtistResponse, claimId),
              data: _conFotos({'response': response}, fotos)))
          .data as Map<String, dynamic>;

  Future<Map<String, dynamic>> setReturnAddress(String claimId, String address) async =>
      (await _dio.post(_con(ApiConstants.claimReturnAddress, claimId), data: {'address': address})).data
          as Map<String, dynamic>;

  Future<Map<String, dynamic>> confirmReturnReceived(String claimId) async =>
      (await _dio.post(_con(ApiConstants.claimReturnReceived, claimId))).data as Map<String, dynamic>;

  Future<Map<String, dynamic>> sendRefundAccount(String claimId, Map<String, dynamic> cuenta) async =>
      (await _dio.post(_con(ApiConstants.claimRefundAccount, claimId), data: cuenta)).data as Map<String, dynamic>;

  Future<Map<String, dynamic>> getMyShipping() async =>
      (await _dio.get(ApiConstants.myShipping)).data as Map<String, dynamic>;

  Future<Map<String, dynamic>> saveMyShipping(Map<String, dynamic> datos) async =>
      (await _dio.put(ApiConstants.myShipping, data: datos)).data as Map<String, dynamic>;
}
