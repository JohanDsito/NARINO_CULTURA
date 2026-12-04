// Notifier de obras con estado fijo y llamadas registradas (sin red).
import 'package:dio/dio.dart';
import 'package:narino_cultura/features/artworks/domain/artwork_model.dart';
import 'package:narino_cultura/features/artworks/domain/artwork_state.dart';
import 'package:narino_cultura/features/artworks/presentation/providers/artwork_provider.dart';

import 'covb_artwork_repo.dart';

class CovbArtworkNotifier extends ArtworkNotifier {
  CovbArtworkNotifier(ArtworkState inicial) : super(CovbArtworkRepo()) {
    state = inicial;
  }

  /// Nombres de las acciones recibidas, con su argumento si lo hay.
  final llamadas = <String>[];

  /// Resultado de `deleteArtwork`, `publish` y `update`.
  bool borrarOk = true;
  ArtworkModel? resultado;
  String? errorAlGuardar;

  /// Si no es null, `publish` lo lanza (p. ej. FaltanDatosParaVender, que el notifier real deja pasar).
  Object? lanzarAlPublicar;

  /// Último formulario enviado a `publish` o `update`.
  FormData? ultimoForm;

  /// Si no es null, borrar/publicar/actualizar esperan a que se complete.
  Future<void>? puerta;

  @override
  Future<void> loadCatalog({bool resetFiltros = false}) async {
    llamadas.add('loadCatalog');
  }

  @override
  Future<void> loadMore() async {
    llamadas.add('loadMore');
  }

  @override
  void setBusqueda(String texto) {
    llamadas.add('setBusqueda:$texto');
    state = state.copyWith(busqueda: texto);
  }

  @override
  void setCategoria(String? categoria) {
    llamadas.add('setCategoria:$categoria');
    state = state.copyWith(
      categoriaFiltro: categoria,
      clearCategoriaFiltro: categoria == null,
    );
  }

  @override
  void aplicarFiltros({
    String? categoria,
    String? tecnica,
    double? precioMin,
    double? precioMax,
    String orden = 'fecha',
  }) {
    llamadas
        .add('aplicarFiltros:$categoria|$tecnica|$precioMin|$precioMax|$orden');
  }

  @override
  void limpiarFiltrosPanel() => llamadas.add('limpiarFiltrosPanel');

  @override
  void limpiarFiltros() => llamadas.add('limpiarFiltros');

  @override
  Future<bool> deleteArtwork(String artworkId) async {
    llamadas.add('delete:$artworkId');
    if (puerta != null) await puerta;
    return borrarOk;
  }

  @override
  Future<ArtworkModel?> publish(FormData formData) async {
    llamadas.add('publish');
    if (puerta != null) await puerta;
    ultimoForm = formData;
    if (lanzarAlPublicar != null) throw lanzarAlPublicar!;
    if (resultado == null && errorAlGuardar != null) {
      state = state.copyWith(errorMessage: errorAlGuardar);
    }
    return resultado;
  }

  @override
  Future<ArtworkModel?> update(String id, FormData formData) async {
    llamadas.add('update:$id');
    if (puerta != null) await puerta;
    ultimoForm = formData;
    if (resultado == null && errorAlGuardar != null) {
      state = state.copyWith(errorMessage: errorAlGuardar);
    }
    return resultado;
  }
}
