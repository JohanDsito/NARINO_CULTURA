// Repositorio de obras en memoria para widget tests (sin red).
import 'package:dio/dio.dart';
import 'package:narino_cultura/features/artworks/data/artwork_repository.dart';
import 'package:narino_cultura/features/artworks/domain/artwork_model.dart';

class CovbArtworkRepo extends ArtworkRepository {
  CovbArtworkRepo({
    this.obras = const [],
    this.total,
    this.categorias = const [],
    this.error,
    this.detalle,
    this.deleteError,
  });

  List<ArtworkModel> obras;
  int? total;
  List<CategoryModel> categorias;

  /// Si no es nulo, `getCatalog`/`getByArtist`/`getDetail` lo lanzan.
  Object? error;
  Object? deleteError;

  /// Si no es null, `getDetail` y `delete` esperan a que se complete.
  Future<void>? puerta;
  ArtworkModel? detalle;

  final catalogoPedido = <({String? search, String? categoria, int page})>[];
  final borradas = <String>[];
  final publicadas = <FormData>[];
  final actualizadas = <String>[];

  @override
  Future<({List<ArtworkModel> artworks, int total})> getCatalog({
    String? search,
    String? categoria,
    String? tecnica,
    double? precioMin,
    double? precioMax,
    String ordenarPor = 'fecha',
    int page = 1,
  }) async {
    catalogoPedido.add((search: search, categoria: categoria, page: page));
    if (error != null) throw error!;
    return (artworks: obras, total: total ?? obras.length);
  }

  @override
  Future<List<CategoryModel>> getCategories() async => categorias;

  @override
  Future<ArtworkModel> getDetail(String id) async {
    if (puerta != null) await puerta;
    if (error != null) throw error!;
    return detalle ?? obras.firstWhere((o) => o.id == id);
  }

  @override
  Future<List<ArtworkModel>> getByArtist(String slug) async {
    if (error != null) throw error!;
    return List.of(obras);
  }

  @override
  Future<void> delete(String id) async {
    if (puerta != null) await puerta;
    if (deleteError != null) throw deleteError!;
    borradas.add(id);
  }

  @override
  Future<ArtworkModel> publish(FormData formData) async {
    if (error != null) throw error!;
    publicadas.add(formData);
    return detalle ?? obras.first;
  }

  @override
  Future<ArtworkModel> update(String id, FormData formData) async {
    if (error != null) throw error!;
    actualizadas.add(id);
    return detalle ?? obras.first;
  }
}
