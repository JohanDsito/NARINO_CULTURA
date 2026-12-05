import '../../../core/utils/centavos.dart';

import 'obra_cotizada.dart';
import 'opcion_entrega.dart';

/// Lo que vende un artista en el carrito o en la orden, con sus formas de entrega.
class GrupoCotizacion {
  const GrupoCotizacion({
    required this.artistaId,
    required this.artista,
    required this.obras,
    required this.subtotal,
    this.diasDespacho,
    required this.opciones,
    this.elegida,
    this.dePrueba = false,
  });

  final String artistaId;
  final String artista;
  final List<ObraCotizada> obras;

  /// En centavos.
  final int subtotal;
  final int? diasDespacho;
  final List<OpcionEntrega> opciones;

  /// La forma de entrega que ya tiene (una orden con entrega), si la tiene.
  final String? elegida;

  /// Si todo lo de este artista es de prueba del piloto: se recoge en el punto de prueba (V-0037, I).
  final bool dePrueba;

  factory GrupoCotizacion.fromJson(Map<String, dynamic> json) => GrupoCotizacion(
        artistaId: '${json['artist_id'] ?? ''}',
        artista: '${json['artist_name'] ?? ''}',
        obras: [
          for (final o in (json['items'] as List? ?? []).cast<Map<String, dynamic>>())
            ObraCotizada('${o['title'] ?? ''}', centavos(o['price'])),
        ],
        subtotal: centavos(json['subtotal']),
        diasDespacho: json['dispatch_days'] as int?,
        opciones: [
          for (final o in (json['options'] as List? ?? []).cast<Map<String, dynamic>>()) OpcionEntrega.fromJson(o),
        ],
        elegida: json['selected'] as String?,
        dePrueba: json['pilot_test'] == true,
      );

  List<OpcionEntrega> get disponibles => [for (final o in opciones) if (o.disponible) o];

  /// La forma elegida para este artista: la de [elecciones]; si no, la que ya tiene la orden; si no, la única
  /// disponible.
  OpcionEntrega? eleccion(Map<String, String> elecciones) {
    final metodo = elecciones[artistaId] ?? elegida;
    for (final o in disponibles) {
      if (o.metodo == metodo) return o;
    }
    return disponibles.length == 1 ? disponibles.single : null;
  }
}
