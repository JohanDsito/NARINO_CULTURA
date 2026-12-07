// Matches backend apps.auctions.models.Auction exactly.
export type AuctionStatus = 'PENDIENTE' | 'ACTIVA' | 'CERRADA' | 'CANCELADA'

export interface Auction {
  id: string
  artwork: string                         // Artwork UUID FK
  seller: string                          // User UUID FK
  base_price: string                      // DecimalField → string
  current_price: string
  /** La puja más baja que se acepta ahora (HU-27) y el incremento que la calcula, en porcentaje */
  minimum_bid?: string
  min_increment_pct?: string
  highest_bidder: string | null           // User UUID FK
  status: AuctionStatus
  starts_at: string
  ends_at: string
  winner: string | null                   // User UUID FK
  artwork_title?: string
  artwork_image_url?: string
  artist_name?: string
  bids_count?: number
  payment_order_id?: string | null
  /** Si el ganador no pagó (#508): cómo terminó la oferta al segundo postor; vacío si no hubo */
  second_offer_status?: '' | 'OFRECIDA' | 'PAGADA' | 'RECHAZADA' | 'VENCIDA'
  created_at: string
  updated_at: string
}

export interface Bid {
  id: string
  auction: string                         // Auction UUID FK
  bidder: string                          // User UUID FK
  amount: string                          // DecimalField → string
  created_at: string
}

/** Puja del historial público (`GET auctions/{id}/bids/`): nombre visible del postor, sin datos personales. */
export interface BidHistoryItem {
  id: string
  amount: string                          // DecimalField → string
  bidder_name: string
  is_mine: boolean
  created_at: string
}

/** Cuerpo para crear una subasta. Las fechas van en ISO con zona (UTC, terminadas en Z). */
export interface AuctionCreatePayload {
  artwork: string
  base_price: string
  starts_at: string
  ends_at: string
}

/** Edición de una subasta PENDIENTE: solo viaja lo que cambió (la obra no se cambia). */
export type AuctionUpdatePayload = Partial<Omit<AuctionCreatePayload, 'artwork'>>
