/// Error del servidor que corresponde a un campo del formulario (p. ej. la
/// regla de clave). La pantalla lo muestra en ese campo, no en un aviso general.
class CampoInvalido implements Exception {
  const CampoInvalido(this.campo, this.mensaje);

  /// Nombre del campo tal como lo envía la API (`password`, `new_password`, `token`).
  final String campo;
  final String mensaje;

  @override
  String toString() => mensaje;
}
