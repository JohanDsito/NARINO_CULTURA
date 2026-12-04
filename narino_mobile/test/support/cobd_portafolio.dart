import 'package:narino_cultura/features/portfolio/data/portfolio_repository.dart';
import 'package:narino_cultura/features/portfolio/domain/portfolio_item_model.dart';

/// Elemento de «Fotos y videos» de prueba.
PortfolioItemModel cobdElemento({
  String id = 'p1',
  bool esVideo = false,
  String titulo = 'Mural del Carnaval',
  String descripcion = 'Pasto, 2025',
  String url = 'https://img.test/mural.jpg',
}) =>
    PortfolioItemModel(
      id: id,
      esVideo: esVideo,
      titulo: titulo,
      descripcion: descripcion,
      url: url,
    );

/// Repositorio de «Fotos y videos» controlado por la prueba: guarda cada llamada y falla con [error] si no es null.
class CobdRepoPortafolio extends PortfolioRepository {
  CobdRepoPortafolio({this.mios = const [], this.publicos = const []});

  List<PortfolioItemModel> mios;
  List<PortfolioItemModel> publicos;
  Object? error;

  /// Si no es null, las acciones (subir, editar, borrar, ordenar) esperan a que se complete.
  Future<void>? puerta;

  final List<({int bytes, String nombre, String titulo, String descripcion})> subidas = [];
  final List<({String id, String titulo, String descripcion})> ediciones = [];
  final List<String> borrados = [];
  final List<List<String>> ordenes = [];

  Future<void> _accion() async {
    if (puerta != null) await puerta;
    if (error != null) throw error!;
  }

  /// Error con que falla leer la lista propia (null = la devuelve).
  Object? errorLista;

  @override
  Future<List<PortfolioItemModel>> getMyPortfolio() async {
    if (errorLista != null) throw errorLista!;
    return mios;
  }

  @override
  Future<List<PortfolioItemModel>> getArtistPortfolio(String slug) async => publicos;

  @override
  Future<PortfolioItemModel> upload({
    required List<int> bytes,
    required String nombreArchivo,
    required String titulo,
    required String descripcion,
  }) async {
    await _accion();
    subidas.add((bytes: bytes.length, nombre: nombreArchivo, titulo: titulo, descripcion: descripcion));
    return cobdElemento(id: 'nuevo', titulo: titulo);
  }

  @override
  Future<PortfolioItemModel> update(String id,
      {required String titulo, required String descripcion}) async {
    await _accion();
    ediciones.add((id: id, titulo: titulo, descripcion: descripcion));
    return cobdElemento(id: id, titulo: titulo, descripcion: descripcion);
  }

  @override
  Future<void> delete(String id) async {
    await _accion();
    borrados.add(id);
  }

  @override
  Future<List<PortfolioItemModel>> reorder(List<String> ids) async {
    await _accion();
    ordenes.add(ids);
    return [for (final id in ids) mios.firstWhere((e) => e.id == id)];
  }
}
