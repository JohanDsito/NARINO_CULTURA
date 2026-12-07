import 'package:flutter/material.dart';

import '../../../../core/theme/nc_theme.dart';

/// Cómo se muestra un tipo de aviso: ícono y acento de carnaval.
///
/// Es una tabla, como `NOTIFICATION_TYPES` en la web y `TipoEventoUi` en eventos: agregar un tipo es una sola
/// entrada aquí, no una rama más en un `switch`.
class TipoAvisoUi {
  const TipoAvisoUi(this.icono, this.acento);

  final IconData icono;
  final NcAccent Function(NcColors nc) acento;

  /// Tipos con estilo propio (`type` del backend: ARTWORK_*, AUCTION_*, EVENT_*, ORDER_*, PAYMENT_*).
  static final Map<String, TipoAvisoUi> registro = {
    'AUCTION_BID': TipoAvisoUi(Icons.gavel_rounded, (nc) => nc.oroA),
    'AUCTION_CLOSED': TipoAvisoUi(Icons.emoji_events_outlined, (nc) => nc.oroA),
    'AUCTION_OPENED': TipoAvisoUi(Icons.campaign_outlined, (nc) => nc.oroA),
    'AUCTION_PENDING': TipoAvisoUi(Icons.hourglass_top_rounded, (nc) => nc.oroA),
    'AUCTION_REJECTED': TipoAvisoUi(Icons.block_rounded, (nc) => nc.tomateA),
    'AUCTION_PAYMENT_EXPIRED': TipoAvisoUi(Icons.timer_off_outlined, (nc) => nc.tomateA),
    // Pago de subastas (#508): recordatorio, oferta al segundo postor, subasta sin pagar y pujas bloqueadas.
    'AUCTION_PAYMENT_REMINDER': TipoAvisoUi(Icons.alarm_rounded, (nc) => nc.oroA),
    'AUCTION_SECOND_OFFER': TipoAvisoUi(Icons.local_offer_outlined, (nc) => nc.oroA),
    'AUCTION_NOT_PAID': TipoAvisoUi(Icons.money_off_rounded, (nc) => nc.tomateA),
    // Revisión de #511: Wompi rechazó el pago antes del plazo y hay una orden nueva para reintentar.
    'AUCTION_PAYMENT_DECLINED': TipoAvisoUi(Icons.credit_card_off_outlined, (nc) => nc.tomateA),
    'BIDS_BLOCKED': TipoAvisoUi(Icons.do_not_disturb_on_outlined, (nc) => nc.tomateA),
    // Un administrador registró la transferencia de una venta (#480).
    'PAYOUT_PAID': TipoAvisoUi(Icons.account_balance_wallet_outlined, (nc) => nc.successA),
    // V-0037: la entrega de las compras, lo retenido que se libera, el pago por otro monto y los datos para vender
    'SHIPMENT_SHIPPED': TipoAvisoUi(Icons.local_shipping_outlined, (nc) => nc.tienda),
    'SHIPMENT_READY': TipoAvisoUi(Icons.storefront_outlined, (nc) => nc.tienda),
    'SHIPMENT_DELIVERED': TipoAvisoUi(Icons.inventory_2_outlined, (nc) => nc.successA),
    'SHIPMENT_DISPATCH_REMINDER': TipoAvisoUi(Icons.alarm_rounded, (nc) => nc.oroA),
    'SHIPMENT_LATE': TipoAvisoUi(Icons.schedule_rounded, (nc) => nc.tomateA),
    'SHIPMENT_CONFIRM_REMINDER': TipoAvisoUi(Icons.inventory_2_outlined, (nc) => nc.tienda),
    'SHIPMENT_PICKUP_REMINDER': TipoAvisoUi(Icons.storefront_outlined, (nc) => nc.oroA),
    'SHIPMENT_PICKUP_STALE': TipoAvisoUi(Icons.schedule_rounded, (nc) => nc.tomateA),
    'PAYOUT_RELEASED': TipoAvisoUi(Icons.account_balance_wallet_outlined, (nc) => nc.oroA),
    'PAYMENT_AMOUNT_MISMATCH': TipoAvisoUi(Icons.warning_amber_rounded, (nc) => nc.tomateA),
    // Un cobro que no pagó el pedido (llegó tarde o repetido): se devuelve, y el aviso de que ya se devolvió
    'PAYMENT_TO_REFUND': TipoAvisoUi(Icons.warning_amber_rounded, (nc) => nc.tomateA),
    'PAYMENT_REFUNDED': TipoAvisoUi(Icons.account_balance_wallet_outlined, (nc) => nc.successA),
    'DATOS_PARA_VENDER': TipoAvisoUi(Icons.storefront_outlined, (nc) => nc.oroA),
    // V-0037 (G): el aviso del cambio de los Términos y de la privacidad
    'TERMINOS_NUEVOS': TipoAvisoUi(Icons.gavel_rounded, (nc) => nc.azulA),
    // V-0037 (F): los reclamos, la cancelación, el retracto y el reembolso
    'RECLAMO_ABIERTO': TipoAvisoUi(Icons.report_problem_outlined, (nc) => nc.tomateA),
    'RESPUESTA_DEL_ARTISTA': TipoAvisoUi(Icons.reply_rounded, (nc) => nc.azulA),
    'CANCELACION_ACEPTADA': TipoAvisoUi(Icons.remove_shopping_cart_outlined, (nc) => nc.tomateA),
    'DIRECCION_DE_DEVOLUCION': TipoAvisoUi(Icons.place_outlined, (nc) => nc.tienda),
    'DEVOLUCION_RECIBIDA': TipoAvisoUi(Icons.assignment_return_outlined, (nc) => nc.tienda),
    'RECLAMO_RESUELTO': TipoAvisoUi(Icons.balance_rounded, (nc) => nc.azulA),
    'CUENTA_PARA_REEMBOLSO': TipoAvisoUi(Icons.account_balance_outlined, (nc) => nc.oroA),
    'REEMBOLSO_HECHO': TipoAvisoUi(Icons.payments_outlined, (nc) => nc.successA),
    'RETRACTO_SIN_DEVOLUCION': TipoAvisoUi(Icons.assignment_return_outlined, (nc) => nc.tomateA),
    // Nueva obra de un artista que sigues.
    'ARTWORK_APPROVED': TipoAvisoUi(Icons.new_releases_outlined, (nc) => nc.catalogo),
    'ARTWORK_PRICE_DROP': TipoAvisoUi(Icons.trending_down_rounded, (nc) => nc.tienda),
    'ARTWORK_REJECTED': TipoAvisoUi(Icons.cancel_outlined, (nc) => nc.tomateA),
    'EVENT_REGISTRATION': TipoAvisoUi(Icons.event_available_rounded, (nc) => nc.eventos),
    // RF24: el evento en el que la persona está inscrita cambió de fecha o de lugar, o se canceló
    'EVENT_CHANGED': TipoAvisoUi(Icons.edit_calendar_outlined, (nc) => nc.eventos),
    'EVENT_CANCELLED': TipoAvisoUi(Icons.event_busy_outlined, (nc) => nc.tomateA),
    // RF40: «Mantén tu perfil al día»
    'PROFILE_REMINDER': TipoAvisoUi(Icons.manage_accounts_outlined, (nc) => nc.catalogo),
    // V-0035: el contacto del perfil ahora se publica solo con el interruptor
    'CONTACTO_PUBLICO': TipoAvisoUi(Icons.privacy_tip_outlined, (nc) => nc.catalogo),
  };

  /// Los demás tipos toman el estilo de su familia, según el prefijo.
  static final Map<String, TipoAvisoUi> familias = {
    'EVENT': TipoAvisoUi(Icons.event_rounded, (nc) => nc.eventos),
    'ORDER': TipoAvisoUi(Icons.shopping_bag_outlined, (nc) => nc.tienda),
    'PAYMENT': TipoAvisoUi(Icons.shopping_bag_outlined, (nc) => nc.tienda),
    'ARTWORK': TipoAvisoUi(Icons.palette_outlined, (nc) => nc.catalogo),
    'AUCTION': TipoAvisoUi(Icons.gavel_rounded, (nc) => nc.oroA),
  };

  /// Cualquier tipo que esta versión no conozca: un aviso genérico que no rompe la bandeja.
  static final TipoAvisoUi generico = TipoAvisoUi(Icons.notifications_none_rounded, (nc) => nc.azulA);

  static TipoAvisoUi de(String tipo) {
    final t = tipo.toUpperCase();
    final propio = registro[t];
    if (propio != null) return propio;
    for (final MapEntry(key: prefijo, value: estilo) in familias.entries) {
      if (t.startsWith(prefijo)) return estilo;
    }
    return generico;
  }
}
