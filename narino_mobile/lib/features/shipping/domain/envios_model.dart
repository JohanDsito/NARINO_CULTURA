/// «Envíos» del artista (V-0037): cómo entrega sus obras y cuánto cobra. Las tarifas van en pesos: `null` es «no envío
/// a esta zona» y 0, envío gratis.
class EnviosModel {
  const EnviosModel({
    this.origen = '',
    this.envia = true,
    this.tarifaLocal,
    this.tarifaDepartamento,
    this.tarifaNacional,
    this.recoger = false,
    this.puntoDeEntrega = '',
    this.horario = '',
    this.diasDespacho = 5,
  });

  /// Código DIVIPOLA del municipio desde donde envía.
  final String origen;
  final bool envia;
  final int? tarifaLocal;
  final int? tarifaDepartamento;
  final int? tarifaNacional;
  final bool recoger;
  final String puntoDeEntrega;
  final String horario;

  /// De 1 a 10 días hábiles.
  final int diasDespacho;

  /// "12000.00" → 12000; null → null.
  static int? _pesos(Object? v) => v == null ? null : double.tryParse('$v')?.round();

  factory EnviosModel.fromJson(Map<String, dynamic> json) => EnviosModel(
        origen: '${json['origin_municipality'] ?? ''}',
        envia: json['ships'] as bool? ?? true,
        tarifaLocal: _pesos(json['rate_local']),
        tarifaDepartamento: _pesos(json['rate_department']),
        tarifaNacional: _pesos(json['rate_national']),
        recoger: json['pickup'] as bool? ?? false,
        puntoDeEntrega: '${json['pickup_address'] ?? ''}',
        horario: '${json['pickup_schedule'] ?? ''}',
        diasDespacho: json['dispatch_days'] as int? ?? 5,
      );

  Map<String, dynamic> toJson() => {
        'origin_municipality': origen,
        'ships': envia,
        'rate_local': tarifaLocal?.toString(),
        'rate_department': tarifaDepartamento?.toString(),
        'rate_national': tarifaNacional?.toString(),
        'pickup': recoger,
        'pickup_address': puntoDeEntrega,
        'pickup_schedule': horario,
        'dispatch_days': diasDespacho,
      };
}
