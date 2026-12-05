/// Un enlace del envío o de un reclamo solo se abre si es http(s), como en la web.
Uri? enlaceSeguro(String valor) {
  final uri = Uri.tryParse(valor);
  return uri != null && (uri.scheme == 'http' || uri.scheme == 'https') && uri.host.isNotEmpty ? uri : null;
}
