import 'package:dio/dio.dart';

import '../../../core/network/api_error.dart';
import '../domain/portfolio_item_model.dart';
import 'portfolio_service.dart';

/// Repositorio de «Fotos y videos»: convierte las respuestas en modelos y los errores en mensajes para la persona.
class PortfolioRepository {
  PortfolioRepository({PortfolioService? service})
      : _service = service ?? PortfolioService();

  final PortfolioService _service;

  List<PortfolioItemModel> _lista(List<dynamic> data) => data
      .whereType<Map>()
      .map((e) => PortfolioItemModel.fromJson(e.cast<String, dynamic>()))
      .toList();

  Future<T> _llamar<T>(Future<T> Function() llamada) async {
    try {
      return await llamada();
    } on DioException catch (e) {
      throw ApiError.message(e, byStatus: const {
        401: 'Inicia sesión para continuar.',
      });
    }
  }

  Future<List<PortfolioItemModel>> getArtistPortfolio(String slug) =>
      _llamar(() async => _lista(await _service.getArtistPortfolio(slug)));

  Future<List<PortfolioItemModel>> getMyPortfolio() =>
      _llamar(() async => _lista(await _service.getMyPortfolio()));

  Future<PortfolioItemModel> upload({
    required List<int> bytes,
    required String nombreArchivo,
    required String titulo,
    required String descripcion,
  }) =>
      _llamar(() async => PortfolioItemModel.fromJson(await _service.upload(
            bytes: bytes,
            nombreArchivo: nombreArchivo,
            titulo: titulo,
            descripcion: descripcion,
          )));

  Future<PortfolioItemModel> update(String id,
          {required String titulo, required String descripcion}) =>
      _llamar(() async => PortfolioItemModel.fromJson(await _service
          .update(id, titulo: titulo, descripcion: descripcion)));

  Future<void> delete(String id) => _llamar(() => _service.delete(id));

  Future<List<PortfolioItemModel>> reorder(List<String> ids) =>
      _llamar(() async => _lista(await _service.reorder(ids)));
}
