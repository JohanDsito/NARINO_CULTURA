import {
  AlarmClock,
  Ban,
  Banknote,
  Bell,
  CalendarCheck,
  CalendarClock,
  CalendarPlus,
  CalendarSync,
  CalendarX,
  CircleDollarSign,
  CircleSlash,
  Clock,
  CreditCard,
  Gavel,
  HandCoins,
  ImageOff,
  ImagePlus,
  Landmark,
  MapPin,
  MessageSquareReply,
  MessageSquareWarning,
  PackageOpen,
  PackageX,
  PackageCheck,
  PenLine,
  Scale,
  ScrollText,
  ShieldCheck,
  Store,
  Truck,
  TriangleAlert,
  ShoppingBag,
  TrendingDown,
  Undo2,
  type LucideIcon,
} from 'lucide-react'

interface NotificationTypeInfo {
  label: string
  icon: LucideIcon
}

/**
 * Tipos de aviso que el backend guarda en la bandeja (`services/notification_inbox.py`, `BUILDERS`).
 * No hay ARTWORK_SOLD: la venta llega a la bandeja como PAYMENT_WEBHOOK (ARTWORK_SOLD solo se manda por correo).
 */
export const NOTIFICATION_TYPES = {
  ARTWORK_APPROVED: { label: 'Obra nueva', icon: ImagePlus },
  ARTWORK_REJECTED: { label: 'Obra no aprobada', icon: ImageOff },
  ARTWORK_PRICE_DROP: { label: 'Bajada de precio', icon: TrendingDown },
  AUCTION_PENDING: { label: 'Subasta en revisión', icon: Clock },
  AUCTION_OPENED: { label: 'Subasta aprobada', icon: Gavel },
  AUCTION_REJECTED: { label: 'Subasta no aprobada', icon: Gavel },
  AUCTION_BID: { label: 'Puja', icon: Gavel },
  AUCTION_CLOSED: { label: 'Subasta finalizada', icon: Gavel },
  AUCTION_PAYMENT_EXPIRED: { label: 'Plazo de pago vencido', icon: Clock },
  // Pago de la subasta (#508): los nombres son los de docs/GLOSARIO.md
  AUCTION_PAYMENT_REMINDER: { label: 'Recordatorio de pago', icon: AlarmClock },
  AUCTION_SECOND_OFFER: { label: 'Oferta de subasta', icon: HandCoins },
  AUCTION_NOT_PAID: { label: 'Subasta sin pagar', icon: CircleSlash },
  AUCTION_PAYMENT_DECLINED: { label: 'Pago rechazado', icon: CreditCard },
  BIDS_BLOCKED: { label: 'Pujas bloqueadas', icon: Ban },
  PAYMENT_WEBHOOK: { label: 'Pago', icon: CircleDollarSign },
  PAYOUT_PAID: { label: 'Pago recibido', icon: Banknote },
  ORDER_RESERVATION_EXPIRED: { label: 'Reserva vencida', icon: ShoppingBag },
  EVENT_REGISTRATION: { label: 'Inscripción', icon: CalendarCheck },
  EVENT_REMINDER: { label: 'Recordatorio de evento', icon: CalendarClock },
  EVENT_PUBLISHED: { label: 'Evento publicado', icon: CalendarPlus },
  // RF24: el evento en el que la persona está inscrita cambió de fecha o de lugar, o se canceló
  EVENT_CHANGED: { label: 'Cambio en un evento', icon: CalendarSync },
  EVENT_CANCELLED: { label: 'Evento cancelado', icon: CalendarX },
  PROFILE_REMINDER: { label: 'Recordatorio de perfil', icon: PenLine },
  // V-0035: el contacto del perfil ahora se publica solo con el interruptor
  CONTACTO_PUBLICO: { label: 'Contacto público', icon: ShieldCheck },
  // V-0037: la entrega de las compras y la liberación del pago al artista
  PAYMENT_AMOUNT_MISMATCH: { label: 'Pago por otro monto', icon: TriangleAlert },
  PAYMENT_TO_REFUND: { label: 'Cobro por devolver', icon: TriangleAlert },
  PAYMENT_REFUNDED: { label: 'Cobro devuelto', icon: Banknote },
  SHIPMENT_SHIPPED: { label: 'Pedido enviado', icon: Truck },
  SHIPMENT_READY: { label: 'Listo para recoger', icon: Store },
  SHIPMENT_DELIVERED: { label: 'Pedido entregado', icon: PackageCheck },
  SHIPMENT_DISPATCH_REMINDER: { label: 'Plazo de despacho', icon: AlarmClock },
  SHIPMENT_LATE: { label: 'Envío atrasado', icon: Clock },
  SHIPMENT_CONFIRM_REMINDER: { label: '¿Recibiste tu obra?', icon: PackageCheck },
  SHIPMENT_PICKUP_REMINDER: { label: 'Tu obra te espera', icon: Store },
  SHIPMENT_PICKUP_STALE: { label: 'Pedido sin recoger', icon: Clock },
  PAYOUT_RELEASED: { label: 'Pago por recibir', icon: Banknote },
  DATOS_PARA_VENDER: { label: 'Datos para vender', icon: Store },
  // V-0037 (G): el aviso del cambio de los Términos y de la privacidad
  TERMINOS_NUEVOS: { label: 'Términos nuevos', icon: ScrollText },
  // V-0037 (F): los reclamos, la cancelación, el retracto y el reembolso
  RECLAMO_ABIERTO: { label: 'Reclamo', icon: MessageSquareWarning },
  RESPUESTA_DEL_ARTISTA: { label: 'Respuesta del artista', icon: MessageSquareReply },
  CANCELACION_ACEPTADA: { label: 'Pedido cancelado', icon: PackageX },
  DIRECCION_DE_DEVOLUCION: { label: 'Devolución', icon: MapPin },
  DEVOLUCION_RECIBIDA: { label: 'Devolución recibida', icon: PackageOpen },
  RECLAMO_RESUELTO: { label: 'Reclamo resuelto', icon: Scale },
  CUENTA_PARA_REEMBOLSO: { label: 'Cuenta para el reembolso', icon: Landmark },
  REEMBOLSO_HECHO: { label: 'Reembolso', icon: HandCoins },
  RETRACTO_SIN_DEVOLUCION: { label: 'Retracto sin devolución', icon: Undo2 },
} as const satisfies Record<string, NotificationTypeInfo>

export type NotificationType = keyof typeof NOTIFICATION_TYPES

/** Etiqueta e ícono de un aviso; un tipo que esta versión no conoce usa uno genérico y no rompe la página. */
export function notificationType(type: string): NotificationTypeInfo {
  return (NOTIFICATION_TYPES as Record<string, NotificationTypeInfo>)[type] ?? { label: 'Aviso', icon: Bell }
}
