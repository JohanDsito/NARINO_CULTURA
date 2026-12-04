// La entrega de las compras (V-0037): los tipos son los de los serializers de `apps/shipping` y `apps/marketplace`.

export type DeliveryMethod = 'ENVIO' | 'RECOGER'
export type ShippingZone = 'LOCAL' | 'DEPARTAMENTO' | 'NACIONAL'
export type ShipmentStatus =
  | 'POR_DESPACHAR'
  | 'ENVIADO'
  | 'LISTO_PARA_RECOGER'
  | 'ENTREGADO'
  | 'EN_RECLAMO'
  | 'CANCELADO'
export type Carrier = 'SERVIENTREGA' | 'INTERRAPIDISIMO' | 'COORDINADORA' | 'ENVIA' | '472' | 'OTRA'

/** Un municipio de la DIVIPOLA (DANE), con su departamento. */
export interface Place {
  code: string
  name: string
  department_code: string
  department_name: string
}

export interface DivipolaDepartment {
  code: string
  name: string
  municipalities: { code: string; name: string }[]
}

export interface Divipola {
  source: string
  updated: string
  departments: DivipolaDepartment[]
}

/** «Envíos» del artista. Una tarifa `null` es «no envío a esta zona»; "0.00", envío gratis. */
export interface ShippingSettings {
  origin_municipality: string
  origin?: Place | null
  ships: boolean
  rate_local: string | null
  rate_department: string | null
  rate_national: string | null
  pickup: boolean
  pickup_address: string
  pickup_schedule: string
  /** A dónde le devuelven una obra por retracto; vacía, el punto de entrega (V-0037, F) */
  return_address: string
  dispatch_days: number
  updated_at?: string
}

/** Una dirección de «Mis direcciones». */
export interface Address {
  id: string
  recipient_name: string
  recipient_phone: string
  municipality: string
  /** null si el municipio salió de la DIVIPOLA: la dirección se sigue mostrando */
  place: Place | null
  address_line: string
  neighborhood: string
  instructions: string
  is_default: boolean
  created_at: string
}

export type AddressInput = Omit<Address, 'id' | 'place' | 'created_at'>

/** Una forma de entrega de un artista para la dirección elegida; si no está, `reason` dice por qué. */
export interface DeliveryOption {
  method: DeliveryMethod
  available: boolean
  cost: string | null
  zone: ShippingZone | ''
  reason: string
}

/** Lo que un artista vende en el carrito o en la orden, con sus formas de entrega. */
export interface QuoteGroup {
  artist_id: string
  artist_name: string
  items: { artwork_id: string; title: string; price: string }[]
  subtotal: string
  dispatch_days: number | null
  /** Obras de prueba del piloto (V-0037, I): solo se recogen en el punto de prueba, sin pedir dirección. */
  pilot_test: boolean
  options: DeliveryOption[]
  selected: DeliveryMethod | null
  shipping_cost: string | null
}

/** La cotización: con una entrega elegida para cada artista trae el envío y el total; si no, `null`. */
export interface Quote {
  groups: QuoteGroup[]
  items_total: string
  shipping_total: string | null
  total: string | null
}

export interface DeliveryChoice {
  artist_id: string
  method: DeliveryMethod
}

/** El envío de una orden y un artista, como lo ve el comprador. */
export interface Shipment {
  id: string
  seller_id: string | null
  artist_name: string
  method: DeliveryMethod
  method_display: string
  zone: ShippingZone | ''
  cost: string
  recipient_name: string
  /** null para el artista cuando la venta ya se cerró (Ley 1581) */
  recipient_phone: string | null
  municipality: string
  municipality_name: string
  department_name: string
  address_line: string | null
  neighborhood: string | null
  instructions: string | null
  /** null mientras la orden no esté pagada */
  pickup_address: string | null
  pickup_schedule: string | null
  /** Solo en la vista del comprador; vacío hasta que se paga */
  pickup_code?: string
  dispatch_days: number
  dispatch_due_date: string | null
  status: ShipmentStatus
  status_display: string
  carrier: Carrier | ''
  carrier_display: string
  tracking_number: string
  tracking_url: string
  proof_image_url: string
  delivery_confirmed_by: '' | 'COMPRADOR' | 'ARTISTA' | 'AUTOMATICA'
  shipped_at: string | null
  ready_at: string | null
  delivered_at: string | null
  /** El último reclamo del envío (V-0037, F) */
  claim: Claim | null
  /** Lo que el comprador puede reportar hoy; no viene en «Mis ventas» */
  claim_reasons?: ClaimReasonOption[]
}

// ---- Reclamos (V-0037, F, RF46) ----

export type ClaimReason = 'NO_LLEGO' | 'DANADA' | 'NO_CORRESPONDE' | 'RETRACTO' | 'CANCELAR'
export type ClaimStatus = 'ABIERTO' | 'POR_REEMBOLSAR' | 'REEMBOLSADO' | 'RECHAZADO'
export type RefundMethod = 'WOMPI' | 'TRANSFERENCIA'

export interface ClaimReasonOption {
  code: ClaimReason
  label: string
}

/** Un reclamo como lo ven el comprador y el artista. */
export interface Claim {
  id: string
  reason: ClaimReason
  reason_display: string
  description: string
  photos: string[]
  status: ClaimStatus
  status_display: string
  return_address: string
  returned_at: string | null
  decided_at: string | null
  decided_by: '' | 'ADMINISTRACION' | 'ARTISTA' | 'AUTOMATICA'
  decision_note: string
  refund_method: RefundMethod | ''
  refund_method_display: string
  refunded_at: string | null
  refund_reference: string
  /** Lo que se le devuelve al comprador: las obras de ese artista y el envío */
  amount: string
  created_at: string
  /** Solo el comprador: le falta escribir la cuenta del reembolso por transferencia */
  needs_refund_account?: boolean
  /** Solo el comprador: «Bancolombia •••• 1234», o vacío */
  refund_account?: string
  /** Solo el artista y la administración: su versión, con sus fotos */
  artist_response?: string
  artist_photos?: string[]
  artist_responded_at?: string | null
}

export interface OpenClaimInput {
  reason: ClaimReason
  description: string
  photos: File[]
}

/** La cuenta del reembolso por transferencia: los mismos campos de los datos de pago del artista. */
export interface RefundAccount {
  holder_name: string
  document_type: 'CC' | 'CE' | 'NIT' | 'PASAPORTE'
  document_number: string
  method: 'BANCO' | 'NEQUI'
  bank_name: string
  account_type: '' | 'AHORROS' | 'CORRIENTE'
  account_number: string
  nequi_phone: string
}

/** Un reclamo en el panel «Reclamos». */
export interface AdminClaim extends Claim {
  order_id: string
  buyer_name: string
  artist_name: string
  /** En un retracto abierto o por reembolsar: días que quedan de los 30 para reembolsar (negativo si ya pasaron) */
  refund_days_left: number | null
  refund_account_ready: boolean
}

export interface AdminClaimDetail extends Omit<AdminClaim, 'refund_account'> {
  shipment: Shipment
  buyer_email: string
  artist_email: string
  refund_account: RefundAccount | null
}

export interface ResolveClaimInput {
  decision: 'COMPRADOR' | 'ARTISTA'
  note: string
  refund_method?: RefundMethod
  refund_reference?: string
}

export interface MarkShippedInput {
  carrier: Carrier
  tracking_number: string
  tracking_url?: string
  proof_image?: File | null
}

/** Lo que le falta a un artista para vender (`missing` en el 400 o 409 del backend). */
export type MissingSaleData = 'payout_account' | 'shipping'

export interface SellerMissingData {
  artist_id: string
  slug: string
  artistic_name: string
  email: string
  for_sale_count: number
  missing: MissingSaleData[]
}
