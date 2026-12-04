import '../../../core/utils/money.dart';

/// La cotización de la entrega (V-0037): lo que vende cada artista, cómo puede entregarlo a la dirección elegida y
/// cuánto cuesta. El servidor calcula la zona y el costo; la app solo suma lo que eligió la persona.

/// Centavos de un valor del backend ("12345.67"), para sumar sin errores de redondeo.
int centavos(Object? valor) {
  final partes = '${valor ?? '0'}'.split('.');
  final pesos = int.tryParse(partes.first) ?? 0;
  final decimales = partes.length > 1 ? '${partes[1]}00'.substring(0, 2) : '00';
  return pesos * 100 + int.parse(decimales);
}

/// "12345.67", como lo espera el backend en `expected_total`.
String decimalDe(int centavos) => '${centavos ~/ 100}.${(centavos % 100).toString().padLeft(2, '0')}';

/// Pesos de unos centavos, para mostrarlos con [formatCOP].
String copDe(int centavos) => formatCOP(centavos / 100);

class OpcionEntrega {
  const OpcionEntrega({
    required this.metodo,
    required this.disponible,
    this.costo,
    this.zona = '',
    this.motivo = '',
  });

  /// `ENVIO` o `RECOGER`.
  final String metodo;
  final bool disponible;

  /// En centavos; null si no está disponible.
  final int? costo;

  /// `LOCAL`, `DEPARTAMENTO`, `NACIONAL` o vacío.
  final String zona;

  /// Si no está, por qué.
  final String motivo;

  factory OpcionEntrega.fromJson(Map<String, dynamic> json) => OpcionEntrega(
        metodo: '${json['method'] ?? ''}',
        disponible: json['available'] == true,
        costo: json['cost'] == null ? null : centavos(json['cost']),
        zona: '${json['zone'] ?? ''}',
        motivo: '${json['reason'] ?? ''}',
      );
}

class ObraCotizada {
  const ObraCotizada(this.titulo, this.precio);

  final String titulo;

  /// En centavos.
  final int precio;
}

class GrupoCotizacion {
  const GrupoCotizacion({
    required this.artistaId,
    required this.artista,
    required this.obras,
    required this.subtotal,
    this.diasDespacho,
    required this.opciones,
    this.elegida,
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

/// Obras, envío y total, en centavos.
typedef TotalesEntrega = ({int obras, int envio, int total});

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
}
