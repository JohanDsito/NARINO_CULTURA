import 'grupo_cotizacion.dart';

/// Obras, envío y total, en centavos.
typedef TotalesEntrega = ({int obras, int envio, int total});

/// La cotización de la entrega (V-0037): lo que vende cada artista, cómo puede entregarlo a la dirección elegida y
/// cuánto cuesta. El servidor calcula la zona y el costo; la app solo suma lo que eligió la persona.
class CotizacionModel {
  const CotizacionModel(this.grupos);

  final List<GrupoCotizacion> grupos;

  factory CotizacionModel.fromJson(Map<String, dynamic> json) => CotizacionModel([
        for (final g in (json['groups'] as List? ?? []).cast<Map<String, dynamic>>()) GrupoCotizacion.fromJson(g),
      ]);

  /// Los totales con lo elegido, o null si a algún artista le falta la forma de entrega.
  TotalesEntrega? totales(Map<String, String> elecciones) {
    var obras = 0;
    var envio = 0;
    for (final g in grupos) {
      final o = g.eleccion(elecciones);
      if (o == null) return null;
      obras += g.subtotal;
      envio += o.costo ?? 0;
    }
    return (obras: obras, envio: envio, total: obras + envio);
  }

  /// Lo elegido para cada artista, como lo espera el backend en `deliveries`; null si falta alguno.
  List<Map<String, String>>? entregas(Map<String, String> elecciones) {
    final lista = <Map<String, String>>[];
    for (final g in grupos) {
      final o = g.eleccion(elecciones);
      if (o == null) return null;
      lista.add({'artist_id': g.artistaId, 'method': o.metodo});
    }
    return lista;
  }

  /// Si alguien eligió envío por transportadora: solo entonces hace falta una dirección.
  bool conEnvio(Map<String, String> elecciones) => grupos.any((g) => g.eleccion(elecciones)?.metodo == 'ENVIO');

  /// Si todo es de prueba del piloto: se recoge en el punto de prueba y no hace falta pedir dirección.
  bool get soloDePrueba => grupos.isNotEmpty && grupos.every((g) => g.dePrueba);
}
