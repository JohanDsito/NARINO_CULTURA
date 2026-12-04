import '../../../core/utils/centavos.dart';

/// Una forma de entrega de un artista para la dirección elegida; si no está, dice por qué.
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
