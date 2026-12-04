import 'package:dio/dio.dart';

import '../../../core/network/api_error.dart';
import '../../../core/network/faltan_datos_para_vender.dart';
import '../domain/auction_model.dart';
import '../domain/pujas_bloqueadas.dart';
import 'auctions_service.dart';

/// Repositorio de subastas: integra endpoints REST y acciones CRUD relacionadas
/// con subastas (listado, detalle, crear, pujar, cancelar, historial).
class AuctionsRepository {
  AuctionsRepository({AuctionsService? service})
    : _service = service ?? AuctionsService();

  final AuctionsService _service;

  Future<List<AuctionModel>> getAuctions({
    String? estado,
    bool mine = false,
    bool participating = false,
  }) async {
    try {
      final data = await _service.getAuctions(
          estado: estado, mine: mine, participating: participating);
      return data
          .whereType<Map>()
          .map((e) => AuctionModel.fromJson(e.cast<String, dynamic>()))
          .toList();
    } on DioException catch (e) {
      throw _err(e);
    }
  }

  Future<AuctionModel> getDetail(String id) async {
    try {
      return AuctionModel.fromJson(await _service.getAuctionDetail(id));
    } on DioException catch (e) {
      throw _err(e);
    }
  }

  Future<AuctionModel> createAuction({
    required String obraId,
    required double precioBase,
    required int duracionDias,
    required DateTime fechaInicio,
  }) async {
    try {
      final data = await _service.createAuction(
        obraId: obraId,
        precioBase: precioBase,
        duracionDias: duracionDias,
        fechaInicio: fechaInicio,
      );
      return AuctionModel.fromJson(data);
    } on DioException catch (e) {
      // V-0037: sin datos de pago o envíos no se abre la subasta; la pantalla lleva a completarlos
      throw FaltanDatosParaVender.de(e) ?? _err(e);
    }
  }

  Future<AuctionModel> updateAuction({
    required String id,
    required double precioBase,
    DateTime? fechaInicio,
    DateTime? fechaFin,
  }) async {
    try {
      return AuctionModel.fromJson(await _service.updateAuction(
        id: id,
        precioBase: precioBase,
        fechaInicio: fechaInicio,
        fechaFin: fechaFin,
      ));
    } on DioException catch (e) {
      throw _err(e);
    }
  }

  Future<void> cancelAuction(String id) async {
    try {
      await _service.deleteAuction(id);
    } on DioException catch (e) {
      throw _err(e);
    }
  }

  /// Lanza [PujasBloqueadas] si el servidor la rechaza por subastas ganadas sin pagar (#508).
  Future<void> bid({required String auctionId, required double monto}) async {
    try {
      await _service.bid(auctionId: auctionId, monto: monto);
    } on DioException catch (e) {
      final data = e.response?.data;
      if (e.response?.statusCode == 403 && data is Map && data['code'] == 'bids_blocked') {
        throw const PujasBloqueadas();
      }
      throw _err(e);
    }
  }

  /// Si la cuenta tiene las pujas bloqueadas (#508). Si no se puede saber, se deja pujar: el servidor igual
  /// rechaza la puja con [PujasBloqueadas].
  Future<bool> pujasBloqueadas() async {
    try {
      return await _service.pujasBloqueadas();
    } on DioException {
      return false;
    }
  }

  String _err(DioException e) =>
      ApiError.message(e, byStatus: const {404: 'Subasta no encontrada.'});
}
