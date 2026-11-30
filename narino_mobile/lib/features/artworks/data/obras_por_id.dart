import 'package:dio/dio.dart';

import '../../../core/constants/api_constants.dart';
import '../../../core/network/paginado.dart';

/// Busca obras por id en la LISTA del catálogo (no en `GET /artworks/{id}/`, que suma una vista cada vez).
///
/// Hace los [recorridos] en orden (filtro y máximo de páginas de cada uno) hasta encontrarlas todas. Si algo falla,
/// devuelve lo que alcanzó a encontrar: quien la usa solo enriquece su lista con estos datos.
Future<Map<String, Map<String, dynamic>>> obrasPorId(
  Dio dio,
  Set<String> ids,
  List<({Map<String, dynamic> query, int maxPaginas})> recorridos,
) async {
  final encontradas = <String, Map<String, dynamic>>{};
  if (ids.isEmpty) return encontradas;
  try {
    for (final r in recorridos) {
      if (encontradas.length == ids.length) break;
      await recorrerPaginas(dio, ApiConstants.artworks, query: r.query, maxPaginas: r.maxPaginas,
          alElemento: (obra) {
        final id = obra['id']?.toString();
        if (id != null && ids.contains(id)) encontradas[id] = obra;
        return encontradas.length < ids.length;
      });
    }
  } catch (_) {
    // Sin enriquecimiento: la lista se muestra con los datos básicos.
  }
  return encontradas;
}
