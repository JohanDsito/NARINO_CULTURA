import 'opcion_filtro.dart';

/// Un filtro de una sola opción, como la ciudad o la disciplina.
class FiltroDesplegable {
  const FiltroDesplegable({
    required this.clave,
    required this.etiqueta,
    required this.todos,
    required this.opciones,
  });

  /// El parámetro de la API.
  final String clave;
  final String etiqueta;

  /// Lo que dice cuando no filtra («Todas», «Todos»).
  final String todos;
  final List<OpcionFiltro> opciones;

  /// El texto de [valor]; si las opciones aún no llegan, el valor tal cual.
  String textoDe(String valor) {
    for (final o in opciones) {
      if (o.valor == valor) return o.texto;
    }
    return valor;
  }
}
