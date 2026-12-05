import '../../../core/utils/json_num.dart';
import 'payout_model.dart';

/// «Mis pagos» (#480): lo que falta por pagarle al artista, lo ya pagado, adónde se le transfiere y cada liquidación.
class MisPagosModel {
  const MisPagosModel({
    this.retenido = 0,
    required this.porPagar,
    required this.pagado,
    required this.destino,
    required this.liquidaciones,
  });

  /// Lo de las ventas cuya entrega todavía no se confirma (V-0037): se libera al entregarse.
  final double retenido;
  final double porPagar;
  final double pagado;

  /// Adónde se le transfiere, enmascarado («Bancolombia •••• 5678, a nombre de Ana»); `null` si no registra sus datos.
  final String? destino;
  final List<PayoutModel> liquidaciones;

  factory MisPagosModel.fromJson(Map<String, dynamic> json) {
    final cuenta = json['payout_account'];
    String? destino;
    if (cuenta is Map) {
      final banco = cuenta['method'] == 'NEQUI' ? 'Nequi' : cuenta['bank_name'];
      destino = '$banco ${cuenta['account']}, a nombre de ${cuenta['holder_name']}';
    }
    return MisPagosModel(
      retenido: parseJsonDoubleOr(json['held_total'], 0),
      porPagar: parseJsonDoubleOr(json['pending_total'], 0),
      pagado: parseJsonDoubleOr(json['paid_total'], 0),
      destino: destino,
      liquidaciones: (json['results'] as List? ?? const [])
          .whereType<Map>()
          .map((e) => PayoutModel.fromJson(e.cast<String, dynamic>()))
          .toList(),
    );
  }
}
