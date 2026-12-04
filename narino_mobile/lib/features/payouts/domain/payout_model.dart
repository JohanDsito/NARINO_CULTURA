import '../../../core/utils/json_num.dart';

/// Una liquidación (#480): lo que la plataforma le debe al artista por una orden pagada.
class PayoutModel {
  const PayoutModel({
    required this.id,
    required this.referenciaOrden,
    required this.obras,
    required this.bruto,
    required this.comisionPorcentaje,
    required this.comision,
    required this.neto,
    required this.estado,
    required this.pagadaEl,
    required this.referenciaTransferencia,
    required this.creadaEl,
  });

  final String id;
  final String referenciaOrden;
  final List<String> obras;
  final double bruto;
  final double comisionPorcentaje;
  final double comision;
  final double neto;

  /// `RETENIDA`, `PENDIENTE`, `PAGADA` o `ANULADA` (`Glosario.liquidacion`).
  final String estado;
  final DateTime? pagadaEl;
  final String referenciaTransferencia;
  final DateTime? creadaEl;

  factory PayoutModel.fromJson(Map<String, dynamic> json) => PayoutModel(
        id: json['id']?.toString() ?? '',
        referenciaOrden: json['order_reference']?.toString() ?? '',
        obras: (json['artworks'] as List? ?? const []).map((e) => e.toString()).toList(),
        bruto: parseJsonDoubleOr(json['gross_amount'], 0),
        comisionPorcentaje: parseJsonDoubleOr(json['commission_percent'], 0),
        comision: parseJsonDoubleOr(json['commission_amount'], 0),
        neto: parseJsonDoubleOr(json['net_amount'], 0),
        estado: json['status']?.toString() ?? 'PENDIENTE',
        pagadaEl: DateTime.tryParse(json['paid_at']?.toString() ?? ''),
        referenciaTransferencia: json['transfer_reference']?.toString() ?? '',
        creadaEl: DateTime.tryParse(json['created_at']?.toString() ?? '')?.toLocal(),
      );
}
