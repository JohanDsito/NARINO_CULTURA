/// No se pudo leer un afiche con IA. [mensaje] es el texto que se le muestra a la persona.
class ErrorAfiche implements Exception {
  const ErrorAfiche(this.mensaje);

  final String mensaje;

  @override
  String toString() => mensaje;
}
