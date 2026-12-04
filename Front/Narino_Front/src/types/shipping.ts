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
