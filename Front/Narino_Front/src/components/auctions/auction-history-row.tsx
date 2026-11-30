import { Link } from 'react-router-dom'
import { ChevronRight, Gavel } from 'lucide-react'

import { Badge, type BadgeVariant } from '@/components/ui/badge'
import { auctionStatus } from '@/constants/labels'
import { ROUTES } from '@/constants/routes'
import type { Auction } from '@/types'
import { formatCurrency } from '@/utils'
import { bidResult } from '@/utils/auctionResult'

const STATUS_VARIANT: Record<string, BadgeVariant> = {
  ACTIVA: 'tomate',
  PENDIENTE: 'oro',
  CERRADA: 'azul',
  CANCELADA: 'secondary',
}

export function AuctionHistoryRow({
  auction,
  userId,
  participant,
}: {
  auction: Auction
  userId: string
  /** `true` en "Mis pujas": muestra el resultado de la persona. */
  participant: boolean
}) {
  const result = participant && userId ? bidResult(auction, userId) : null
  return (
    <Link
      to={ROUTES.AUCTION_DETAIL(auction.id)}
      className="flex items-center gap-4 rounded-card border border-border bg-bg-card p-3 no-underline hover:shadow-card transition-shadow"
    >
      <div className="h-16 w-16 shrink-0 overflow-hidden rounded-input bg-bg-subtle flex items-center justify-center">
        {auction.artwork_image_url ? (
          <img src={auction.artwork_image_url} alt="" className="h-full w-full object-cover" />
        ) : (
          <Gavel size={20} className="text-text-muted" aria-hidden />
        )}
      </div>
      <div className="min-w-0 flex-1">
        <p className="truncate font-body font-semibold text-text-primary">{auction.artwork_title ?? 'Obra'}</p>
        <div className="mt-1 flex flex-wrap gap-1.5">
          <Badge variant={STATUS_VARIANT[auction.status] ?? 'secondary'}>{auctionStatus(auction.status).label}</Badge>
          {result && <Badge variant={result.variant}>{result.label}</Badge>}
        </div>
        <p className="mt-1 font-display font-bold text-oro">{formatCurrency(auction.current_price)}</p>
      </div>
      <ChevronRight size={18} className="text-text-muted" aria-hidden />
    </Link>
  )
}
