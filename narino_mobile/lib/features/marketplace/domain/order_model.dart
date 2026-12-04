import '../../../core/utils/money.dart';
import '../../shipping/domain/envio_model.dart';
import 'order_item_model.dart';

export 'order_item_model.dart';

/// Modelo de dominio que representa una orden de compra/venta en el marketplace.
class OrderModel {
  const OrderModel({
    required this.id,
    required this.estado,
    required this.total,
    required this.creadoEn,
    required this.items,
    this.comprobantePdfUrl,
    this.wompiPaymentUrl,
    this.montoVendedor,
    this.esSegundaOferta = false,
    this.esDePrueba = false,
    this.esSubasta = false,
    this.pagarAntesDe,
    this.envios = const [],
    this.envioDeLaVenta,
  });

  final String id;
  final String estado;
  final double total;
  final DateTime creadoEn;
  final List<OrderItemModel> items;
  final String? comprobantePdfUrl;
  final String? wompiPaymentUrl;

  /// Solo en "Mis ventas": lo que le corresponde al artista (`seller_amount`).
  /// Si el backend aún no lo envía, es `null` y se usa [total].
  final double? montoVendedor;

  /// Orden ofrecida al segundo mejor postor porque el ganador no pagó (#508): se paga o se rechaza.
  final bool esSegundaOferta;

  /// Una compra de prueba del piloto (V-0037, I): no se entrega nada.
  final bool esDePrueba;

  /// Orden de una subasta ganada (`order_type` SUBASTA): si el pago se rechaza antes del plazo, la obra sigue
  /// reservada y la orden se reemplaza por otra para reintentar (revisión de #511).
  final bool esSubasta;

  /// Plazo para pagar (`payment_due_at`), si la orden lo tiene.
  final DateTime? pagarAntesDe;

  /// Cómo se entrega lo de cada artista (V-0037). Una orden por pagar sin envíos (una subasta ganada o una compra de
  /// antes de la 1.15.0) todavía no se puede pagar: primero se elige la entrega.
  final List<EnvioModel> envios;

  /// Solo en «Mis ventas»: a quién y a dónde entregar lo de este artista (`shipment`); null en las ventas de antes de
  /// la 1.15.0.
  final EnvioModel? envioDeLaVenta;

  /// Una venta pagada cuya entrega sigue en curso, o con un reclamo abierto (EN_RECLAMO, donde el artista ve lo que
  /// reportó el comprador y lo que le toca hacer): va en «Pedidos por entregar».
  bool get porEntregar =>
      isCompletado &&
      const {'POR_DESPACHAR', 'ENVIADO', 'LISTO_PARA_RECOGER', 'EN_RECLAMO'}.contains(envioDeLaVenta?.estado);

  /// Lo que se cobra de envío, en pesos.
  double get costoEnvio => envios.fold(0, (s, e) => s + e.costo / 100);

  /// Monto a mostrar en una venta.
  double get montoVenta => montoVendedor ?? total;

  factory OrderModel.fromJson(Map<String, dynamic> json) => OrderModel(
        id: json['id']?.toString() ?? json['order_id']?.toString() ?? '',
        estado: switch ((json['status'] ?? json['estado'] ?? 'PENDIENTE')
            .toString()
            .toUpperCase()) {
          'PAGADO' => 'completado',
          'CANCELADO' => 'fallido',
          'REEMBOLSADO' => 'reembolsado',
          _ => 'pendiente',
        },
        total: double.tryParse(
              (json['total_amount'] ?? json['total'] ?? 0).toString(),
            ) ??
            0,
        creadoEn: DateTime.tryParse(json['created_at']?.toString() ??
                json['creado_en']?.toString() ??
                '') ??
            DateTime.now(),
        items: (json['items'] as List? ?? [])
            .map((e) => OrderItemModel.fromJson(e as Map<String, dynamic>))
            .toList(),
        comprobantePdfUrl: json['comprobante_pdf_url']?.toString(),
        wompiPaymentUrl: json['wompi_payment_url']?.toString(),
        montoVendedor: json['seller_amount'] == null
            ? null
            : double.tryParse(json['seller_amount'].toString()),
        esSegundaOferta: json['is_second_offer'] == true,
        esDePrueba: json['is_pilot_test'] == true,
        esSubasta: json['order_type'] == 'SUBASTA',
        pagarAntesDe:
            DateTime.tryParse(json['payment_due_at']?.toString() ?? '')
                ?.toLocal(),
        envios: [
          for (final e in (json['shipments'] as List? ?? []).cast<Map<String, dynamic>>()) EnvioModel.fromJson(e),
        ],
        envioDeLaVenta:
            json['shipment'] is Map<String, dynamic> ? EnvioModel.fromJson(json['shipment'] as Map<String, dynamic>) : null,
      );

  bool get isPendiente => estado == 'pendiente';
  bool get isCompletado => estado == 'completado';
  bool get isFallido => estado == 'fallido';
  bool get isReembolsado => estado == 'reembolsado';

  String get totalFormateado {
    return '${formatCOP(total)} COP';
  }
}
