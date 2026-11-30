import 'package:dio/dio.dart';

/// Respuestas de listas de DRF: según la vista llegan como lista simple o paginadas como `{count, next, results}`.

/// Los elementos de una respuesta de lista, venga simple o paginada. Cualquier otra cosa (texto, `null`, un mapa sin
/// `results`) da una lista vacía en vez de romper.
List<dynamic> resultadosDe(Object? data) {
  if (data is List) return data;
  if (data is Map && data['results'] is List) return data['results'] as List;
  return const [];
}

/// La URL de la página siguiente (`next`), o `null` si no hay más.
String? siguienteDe(Object? data) {
  final next = data is Map ? data['next']?.toString() : null;
  return (next != null && next.isNotEmpty) ? next : null;
}

/// Recorre una lista paginada siguiendo `next` y entrega cada elemento a [alElemento].
///
/// Se detiene cuando se acaban las páginas, al llegar a [maxPaginas] o cuando [alElemento] devuelve `false`
/// (por ejemplo, porque ya encontró lo que buscaba). [query] solo va en la primera petición: `next` ya trae los
/// parámetros.
Future<void> recorrerPaginas(
  Dio dio,
  String url, {
  Map<String, dynamic>? query,
  int? maxPaginas,
  required bool Function(Map<String, dynamic> elemento) alElemento,
}) async {
  String? siguiente = url;
  var parametros = query;
  var paginas = 0;
  while (siguiente != null && (maxPaginas == null || paginas < maxPaginas)) {
    final r = await dio.get(siguiente, queryParameters: parametros);
    parametros = null;
    paginas++;
    for (final item in resultadosDe(r.data).whereType<Map>()) {
      if (!alElemento(item.cast<String, dynamic>())) return;
    }
    siguiente = siguienteDe(r.data);
  }
}
