/// Una opción de un filtro: lo que se manda al servidor y lo que lee la persona.
class OpcionFiltro {
  const OpcionFiltro(this.valor, this.texto);

  /// Para listas que vienen del servidor, donde el valor ya es legible (ciudades, disciplinas).
  const OpcionFiltro.igual(String valor) : this(valor, valor);

  final String valor;
  final String texto;
}
