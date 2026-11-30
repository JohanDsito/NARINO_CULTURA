import type { BadgeVariant } from '@/components/ui/badge'
import type { Auction } from '@/types'

/** Cómo le va a quien pujó: solo en "Mis pujas" y cuando se sabe. */
export function bidResult(auction: Auction, userId: string): { label: string; variant: BadgeVariant } | null {
  if (auction.winner === userId) return { label: 'Ganaste', variant: 'verde' }
  if (auction.status === 'CERRADA') return { label: 'No ganaste', variant: 'tomate' }
  if (auction.status !== 'ACTIVA') return null
  return auction.highest_bidder === userId
    ? { label: 'Vas ganando', variant: 'verde' }
    : { label: 'Te superaron', variant: 'tomate' }
}
