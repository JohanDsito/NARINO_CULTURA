// Backend: GET /api/v1/notifications/ (apps/notifications/serializers.py)
export interface AppNotification {
  id: string
  type: string                            // ver NOTIFICATION_TYPES; un tipo desconocido usa un ícono genérico
  title: string
  body: string
  data: {
    url?: string                          // ruta de la web a la que lleva el aviso
    artwork_id?: string                   // ARTWORK_APPROVED, ARTWORK_PRICE_DROP y ARTWORK_REJECTED
    auction_id?: string
    reason?: string                       // ARTWORK_REJECTED: motivo de la moderación (ya va dentro de `body`)
    old_price?: string                    // ARTWORK_PRICE_DROP
    new_price?: string
    [key: string]: unknown
  }
  read: boolean
  read_at: string | null
  created_at: string
}
