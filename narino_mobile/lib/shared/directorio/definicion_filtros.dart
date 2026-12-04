import 'filtro_desplegable.dart';
import 'opcion_filtro.dart';

/// Qué filtros tiene un directorio: los desplegables, un interruptor (respaldo o verificado) y los órdenes.
class DefinicionFiltros {
  const DefinicionFiltros({
    required this.desplegables,
    required this.claveInterruptor,
    required this.etiquetaInterruptor,
    required this.ordenes,
  });

  final List<FiltroDesplegable> desplegables;

  /// El parámetro del interruptor; encendido manda `true`.
  final String claveInterruptor;
  final String etiquetaInterruptor;

  /// El primero es el orden del servidor (valor vacío).
  final List<OpcionFiltro> ordenes;

  /// El texto de la píldora de un filtro elegido.
  String textoDe(String clave, String valor) {
    if (clave == claveInterruptor) return etiquetaInterruptor;
    for (final d in desplegables) {
      if (d.clave == clave) return d.textoDe(valor);
    }
    for (final o in ordenes) {
      if (o.valor == valor) return o.texto;
    }
    return valor;
  }
}
