/// Error del servidor que corresponde a un campo del formulario (p. ej. la
/// regla de clave). La pantalla lo muestra en ese campo, no en un aviso general.
class CampoInvalido implements Exception {
  const CampoInvalido(this.campo, this.mensaje,
      {this.otros = const {}, this.general});

  /// Nombre del campo tal como lo envía la API (`password`, `new_password`, `token`).
  final String campo;
  final String mensaje;

  /// Otros campos con error en la misma respuesta (campo → mensaje).
  final Map<String, String> otros;

  /// Mensajes de la misma respuesta que no corresponden a ningún campo del
  /// formulario (se muestran en el aviso general).
  final String? general;

  /// Todos los errores por campo, el principal primero.
  Map<String, String> get errores => {campo: mensaje, ...otros};

  @override
  String toString() => mensaje;
}
