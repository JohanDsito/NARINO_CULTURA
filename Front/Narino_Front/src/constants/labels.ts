import type { BadgeVariant } from '@/components/ui/badge'
import type { UserRole } from '@/types'

// Etiquetas en español de los valores que envía el backend. Los estados y roles siguen el glosario
// (docs/GLOSARIO.md): una sola etiqueta por valor, igual que en la app. Los colores usan los tokens del
// design system para que funcionen en modo claro y oscuro.

/** Rol: la etiqueta del glosario (los valores `UserRole` de la web se traducen del backend en `types/auth`). */
export const ROLE_LABELS: Record<UserRole, string> = {
  artist: 'Artista',
  buyer: 'Comprador',
  cultural_manager: 'Gestor cultural',
  admin: 'Administrador',
}

/** Estado de una obra: etiqueta, plural (pestañas y filtros) y variante de `Badge`. */
export const ARTWORK_STATUS: Record<
  string,
  { label: string; plural: string; variant: BadgeVariant }
> = {
  DISPONIBLE: { label: 'Disponible', plural: 'Disponibles', variant: 'verde' },
  EN_SUBASTA: { label: 'En subasta', plural: 'En subasta', variant: 'oro' },
  VENDIDA: { label: 'Vendida', plural: 'Vendidas', variant: 'secondary' },
  INACTIVA: { label: 'Inactiva', plural: 'Inactivas', variant: 'secondary' },
}

/** La marca de una obra de prueba del piloto (V-0036), la misma en la web y en la app. */
export const OBRA_DE_PRUEBA = 'Obra de prueba del piloto'

export function artworkStatus(status: string) {
  return (
    ARTWORK_STATUS[status] ?? { label: status, plural: status, variant: 'secondary' as BadgeVariant }
  )
}

/**
 * Tipos de evento del backend (`Event.Type`) con su nombre y su color. Agregar un tipo es una sola entrada aquí,
 * como en la app (`TipoEventoUi`).
 */
export const EVENT_TYPES = [
  { value: 'CONCIERTO', label: 'Concierto', className: 'bg-azul-tint text-azul' },
  { value: 'EXPOSICION', label: 'Exposición', className: 'bg-magenta-tint text-magenta' },
  { value: 'TALLER', label: 'Taller', className: 'bg-verde-tint text-verde' },
  { value: 'FERIA', label: 'Feria', className: 'bg-naranja-tint text-naranja' },
  { value: 'ESPECTACULO', label: 'Espectáculo', className: 'bg-tomate-tint text-tomate' },
  { value: 'OTRO', label: 'Otro', className: 'bg-bg-subtle text-text-secondary' },
] as const

export type EventTypeInfo = (typeof EVENT_TYPES)[number]

const OTHER_EVENT_TYPE = EVENT_TYPES[EVENT_TYPES.length - 1]

/** Nombre y color de un tipo de evento. Uno que esta versión no conoce se muestra como "Otro", igual que en la app. */
export function eventType(type: string): EventTypeInfo {
  return EVENT_TYPES.find((t) => t.value === type) ?? OTHER_EVENT_TYPE
}

export const ORDER_STATUS_LABELS: Record<string, { label: string; plural: string; color: string }> = {
  PENDIENTE: { label: 'Pendiente', plural: 'Pendientes', color: 'bg-oro-pale text-oro' },
  PAGADO: { label: 'Pagado', plural: 'Pagados', color: 'bg-selva-pale text-selva' },
  CANCELADO: { label: 'Cancelado', plural: 'Cancelados', color: 'bg-error/10 text-error' },
  REEMBOLSADO: { label: 'Reembolsado', plural: 'Reembolsados', color: 'bg-indigo-pale text-indigo' },
}

/**
 * Estado de una liquidación al artista (`Payout.Status`, #480). V-0037: nace RETENIDA y queda PENDIENTE («Por pagar»)
 * cuando la obra se entregó y pasó el plazo del retracto.
 */
export const PAYOUT_STATUS: Record<string, { label: string; plural: string; color: string }> = {
  RETENIDA: { label: 'Retenida', plural: 'Retenidas', color: 'bg-indigo-pale text-indigo' },
  PENDIENTE: { label: 'Por pagar', plural: 'Por pagar', color: 'bg-oro-pale text-oro' },
  PAGADA: { label: 'Pagada', plural: 'Pagadas', color: 'bg-selva-pale text-selva' },
  ANULADA: { label: 'Anulada', plural: 'Anuladas', color: 'bg-error/10 text-error' },
}

export const ORDER_TYPE_LABELS: Record<string, string> = {
  COMPRA_DIRECTA: 'Compra directa',
  SUBASTA: 'Subasta',
}

export const TRANSACTION_STATUS_LABELS: Record<string, { label: string; color: string }> = {
  PENDIENTE: { label: 'Pendiente', color: 'bg-oro-pale text-oro' },
  APROBADO: { label: 'Aprobado', color: 'bg-selva-pale text-selva' },
  RECHAZADO: { label: 'Rechazado', color: 'bg-error/10 text-error' },
  REEMBOLSADO: { label: 'Reembolsado', color: 'bg-indigo-pale text-indigo' },
  MONTO_DISTINTO: { label: 'Monto distinto: por reembolsar', color: 'bg-error/10 text-error' },
  POR_REEMBOLSAR: { label: 'Por reembolsar', color: 'bg-error/10 text-error' },
}

/** Por qué se devuelve un cobro que no pagó el pedido (`Transaction.RefundReason`). */
export const REFUND_REASON_LABELS: Record<string, string> = {
  MONTO_DISTINTO: 'El monto no es el total del pedido',
  FUERA_DE_PLAZO: 'El pedido ya no estaba por pagar',
  REPETIDO: 'El pedido ya estaba pagado',
}

/** Estado del envío de una compra (`Shipment.Status`, V-0037): etiqueta, plural y color. */
export const SHIPMENT_STATUS: Record<string, { label: string; plural: string; color: string }> = {
  POR_DESPACHAR: { label: 'Por despachar', plural: 'Por despachar', color: 'bg-oro-pale text-oro' },
  ENVIADO: { label: 'Enviado', plural: 'Enviados', color: 'bg-azul-tint text-azul' },
  LISTO_PARA_RECOGER: { label: 'Listo para recoger', plural: 'Listos para recoger', color: 'bg-azul-tint text-azul' },
  ENTREGADO: { label: 'Entregado', plural: 'Entregados', color: 'bg-selva-pale text-selva' },
  EN_RECLAMO: { label: 'En reclamo', plural: 'En reclamo', color: 'bg-error/10 text-error' },
  CANCELADO: { label: 'Cancelado', plural: 'Cancelados', color: 'bg-bg-subtle text-text-muted' },
}

/** Etiqueta y color de un envío; uno que esta versión no conoce se muestra con su valor, sin romper la pantalla. */
export function shipmentStatus(status: string) {
  return SHIPMENT_STATUS[status] ?? { label: status, plural: status, color: 'bg-bg-subtle text-text-muted' }
}

/** Transportadoras de «Marcar como enviada» (`Shipment.Carrier`), en el orden del backend. */
export const CARRIERS = [
  { value: 'SERVIENTREGA', label: 'Servientrega' },
  { value: 'INTERRAPIDISIMO', label: 'Interrapidísimo' },
  { value: 'COORDINADORA', label: 'Coordinadora' },
  { value: 'ENVIA', label: 'Envía' },
  { value: '472', label: '4-72' },
  { value: 'OTRA', label: 'Otra' },
] as const

/** Zona de un envío vista por el comprador (`Zone` del backend). */
export const ZONE_LABELS: Record<string, string> = {
  LOCAL: 'Mismo municipio del artista',
  DEPARTAMENTO: 'Resto del departamento',
  NACIONAL: 'Resto de Colombia',
}

/** Estado del envío de un aviso (NotificationLog.Status del backend, con sus mismas etiquetas). */
export const NOTIFICATION_LOG_STATUS: Record<string, { label: string; color: string }> = {
  PENDIENTE: { label: 'Pendiente', color: 'bg-oro-pale text-oro' },
  ENVIADO: { label: 'Enviado', color: 'bg-selva-pale text-selva' },
  FALLIDO: { label: 'Fallido', color: 'bg-error/10 text-error' },
  SIN_CORREO: { label: 'Sin correo', color: 'bg-bg-subtle text-text-muted' },
}

/** Estado de una subasta: etiqueta y plural (pestañas). */
export const AUCTION_STATUS: Record<string, { label: string; plural: string }> = {
  PENDIENTE: { label: 'En revisión', plural: 'En revisión' },
  ACTIVA: { label: 'En curso', plural: 'En curso' },
  CERRADA: { label: 'Finalizada', plural: 'Finalizadas' },
  CANCELADA: { label: 'Cancelada', plural: 'Canceladas' },
}

/** Etiqueta y plural de una subasta; con un estado desconocido devuelve el valor tal cual (no se cae). */
export function auctionStatus(status: string) {
  return AUCTION_STATUS[status] ?? { label: status, plural: status }
}

export const AGGREGATION_TYPE_LABELS: Record<string, string> = {
  SOLISTA: 'Solista',
  BANDA: 'Banda',
  DJ: 'DJ',
  COLECTIVO: 'Colectivo',
  DUO: 'Dúo',
  TRIO: 'Trío',
}

export const MUSICAL_WORK_TYPE_LABELS: Record<string, string> = {
  VIDEO: 'Video',
  LIVE: 'En vivo',
  STUDIO: 'Estudio',
  COVER: 'Cover',
  PODCAST: 'Podcast',
}

/** Medio de pago que reporta Wompi (Transaction.payment_method). */
export const PAYMENT_METHOD_LABELS: Record<string, string> = {
  CARD: 'tarjeta',
  PSE: 'PSE',
  NEQUI: 'Nequi',
  BANCOLOMBIA_TRANSFER: 'transferencia Bancolombia',
  BANCOLOMBIA_QR: 'QR Bancolombia',
  DAVIPLATA: 'Daviplata',
}

/** Textos del botón Compartir de la obra (mismos que la hoja de la app móvil). */
export const SHARE_LABELS = {
  button: 'Compartir',
  menuTitle: 'Compartir obra',
  whatsapp: 'WhatsApp',
  facebook: 'Facebook',
  copyLink: 'Copiar enlace',
  copied: 'Enlace copiado al portapapeles',
  copyFailed: 'No se pudo copiar el enlace.',
  invite: 'Descubre esta obra en Nariño Cultura:',
} as const

/** Técnicas del filtro del catálogo: la misma lista de la app (kTecnicasNarino). */
export const ARTWORK_TECHNIQUES = [
  'Barniz de Pasto',
  'Tamo',
  'Talla en madera',
  'Acuarela',
  'Óleo',
  'Acrílico',
  'Lápiz',
  'Carboncillo',
  'Serigrafía',
  'Tejido',
  'Cerámica a mano',
  'Fundición',
  'Fotografía análoga',
  'Fotografía digital',
  'Otra',
] as const

/** Orden del catálogo, igual que la app: valor de ?ordering= y su nombre. */
export const ARTWORK_ORDERINGS = [
  { value: '-created_at', label: 'Más recientes' },
  { value: '-views_count', label: 'Más vistas' },
  { value: 'price', label: 'Menor precio' },
  { value: '-price', label: 'Mayor precio' },
] as const


/** Tipos de «Fotos y videos» (docs/GLOSARIO.md, notas). */
export const PORTFOLIO_KIND_LABELS: Record<'IMAGEN' | 'VIDEO', string> = {
  IMAGEN: 'Foto',
  VIDEO: 'Video',
}

/** Motivo de cada recomendación (RF31), igual que en docs/GLOSARIO.md y en la app. */
export const RECOMMENDATION_REASONS: Record<string, string> = {
  FOLLOWED_ARTIST: 'Artista que sigues',
  CATEGORY: 'Por tus categorías',
  POPULAR: 'Popular esta semana',
  EVENT_TYPE: 'Por tus eventos',
  UPCOMING: 'Próximamente',
  // Música recomendada (V-0033)
  FOLLOWED_MUSICIAN: 'Músico que sigues',
  GENRE: 'Por tus géneros',
  NEW: 'Nuevo',
  MOST_FOLLOWED: 'Lo más seguido',
}

/** Un motivo que esta versión no conoce se muestra como «Recomendado» y no rompe la página. */
export function recommendationReason(code: string): string {
  return RECOMMENDATION_REASONS[code] ?? 'Recomendado'
}

/** Tipo de perfil del artista (RF41), con la etiqueta del glosario. */
export const PROFILE_TYPES: Record<string, string> = {
  INDIVIDUAL: 'Creador individual',
  TALLER: 'Taller o agrupación',
}

/** Un tipo que esta versión no conoce se muestra como «Creador individual» y no rompe la página. */
export function profileType(code: string): string {
  return PROFILE_TYPES[code] ?? PROFILE_TYPES.INDIVIDUAL
}

/** Insignia del respaldo institucional (RF43). */
export const ENDORSEMENT_LABEL = 'Respaldo de Corpocarnaval'
