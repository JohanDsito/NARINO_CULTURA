import { useId, useState } from 'react'
import { useQuery } from '@tanstack/react-query'
import { Link } from 'react-router-dom'
import { Gavel } from 'lucide-react'

import { getAuctions } from '@/api/auctions.api'
import { AuctionHistoryRow } from '@/components/auctions/auction-history-row'
import { PageShell } from '@/components/layout/page-shell'
import { Button } from '@/components/ui/button'
import { ROLE } from '@/constants/roles'
import { auctionStatus } from '@/constants/labels'
import { ROUTES } from '@/constants/routes'
import { useAuthStore } from '@/store/authStore'
import type { AuctionStatus } from '@/types'
import { cn } from '@/utils'

type Mode = 'participant' | 'seller'

const STATUSES: (AuctionStatus | null)[] = [null, 'ACTIVA', 'PENDIENTE', 'CERRADA', 'CANCELADA']

const EMPTY: Record<Mode, { title: string; text: string }> = {
  participant: {
    title: 'Aún no has pujado',
    text: 'Aquí verás las subastas en las que participes y cómo te va en cada una.',
  },
  seller: {
    title: 'No has abierto subastas',
    text: 'Abre una con una de tus obras disponibles.',
  },
}

/** "Mi historial de subastas": Mis pujas (?participating=true) y Mis subastas (?mine=true), por estado. */
export default function AuctionHistoryPage() {
  const idPestanas = useId()
  const user = useAuthStore((s) => s.user)
  const [mode, setMode] = useState<Mode>('participant')
  const [status, setStatus] = useState<AuctionStatus | null>(null)

  const { data, isLoading, isError, refetch } = useQuery({
    queryKey: ['auction-history', mode, status],
    queryFn: () =>
      getAuctions({
        ...(status && { status }),
        page_size: 50,
        ...(mode === 'participant' ? { participating: true } : { mine: true }),
      }),
  })
  const auctions = Array.isArray(data) ? data : (data?.results ?? [])
  const isArtist = user?.role === ROLE.artist

  return (
    <div className="min-h-screen">
      <PageShell
        eyebrow="Subastas"
        accent="oro"
        title="Mi historial de subastas"
        actions={
          isArtist ? (
            <Button asChild variant="gold">
              <Link to={ROUTES.AUCTION_NEW}>Abrir subasta</Link>
            </Button>
          ) : undefined
        }
      >
        <div role="tablist" aria-label="Historial" className="mt-6 flex gap-2 border-b border-border">
          {(
            [
              ['participant', 'Mis pujas'],
              ['seller', 'Mis subastas'],
            ] as const
          ).map(([value, label]) => (
            <button
              key={value}
              id={`${idPestanas}-${value}`}
              type="button"
              role="tab"
              aria-selected={mode === value}
              aria-controls={`${idPestanas}-panel`}
              onClick={() => setMode(value)}
              className={cn(
                'px-4 py-2 font-body text-sm font-medium border-b-2 -mb-px transition-colors',
                mode === value ? 'border-oro text-oro' : 'border-transparent text-text-muted hover:text-text-primary',
              )}
            >
              {label}
            </button>
          ))}
        </div>

        {/* El panel de la pestaña elegida (WAI-ARIA: cada role=tab controla su role=tabpanel) */}
        <div id={`${idPestanas}-panel`} role="tabpanel" aria-labelledby={`${idPestanas}-${mode}`}>
        <div role="group" aria-label="Estado" className="mt-4 flex flex-wrap gap-2">
          {STATUSES.map((value) => (
            <button
              key={value ?? 'todas'}
              type="button"
              aria-pressed={status === value}
              onClick={() => setStatus(value)}
              className={cn(
                'rounded-full border px-3.5 py-1 font-body text-[13px] font-semibold transition-colors',
                status === value
                  ? 'border-oro-fill bg-oro-fill text-on-oro'
                  : 'border-border text-text-primary hover:border-oro',
              )}
            >
              {value ? auctionStatus(value).plural : 'Todas'}
            </button>
          ))}
        </div>

        <div className="mt-6">
          {isLoading ? (
            <p className="font-body text-sm text-text-muted">Cargando tu historial…</p>
          ) : isError ? (
            <div className="flex flex-col items-center gap-3 py-16 text-center">
              <p className="font-body text-sm text-text-muted">No pudimos cargar el historial</p>
              <Button variant="outline" onClick={() => refetch()}>
                Reintentar
              </Button>
            </div>
          ) : auctions.length === 0 ? (
            <div className="flex flex-col items-center gap-2 py-16 text-center">
              <Gavel size={36} className="text-text-muted opacity-40" aria-hidden />
              <p className="font-body font-semibold text-text-primary">{EMPTY[mode].title}</p>
              <p className="font-body text-sm text-text-muted">{EMPTY[mode].text}</p>
            </div>
          ) : (
            <ul className="space-y-3">
              {auctions.map((auction) => (
                <li key={auction.id}>
                  <AuctionHistoryRow auction={auction} userId={user?.id ?? ''} participant={mode === 'participant'} />
                </li>
              ))}
            </ul>
          )}
        </div>
        </div>
      </PageShell>
    </div>
  )
}
