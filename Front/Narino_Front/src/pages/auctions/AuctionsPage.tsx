import { useState } from 'react'
import { useQuery } from '@tanstack/react-query'
import { Link } from 'react-router-dom'
import { Gavel, Clock } from 'lucide-react'
import { formatDistanceToNow } from 'date-fns'
import { es } from 'date-fns/locale'
import { getAuctions } from '@/api/auctions.api'
import { Card } from '@/components/ui/card'
import { ArtworkImage } from '@/components/artworks/artwork-image'
import { Badge } from '@/components/ui/badge'
import { Button } from '@/components/ui/button'
import { PageShell } from '@/components/layout/page-shell'
import { AUCTION_STATUS, auctionStatus } from '@/constants/labels'
import { ROLE } from '@/constants/roles'
import { ROUTES } from '@/constants/routes'
import { useAuthStore } from '@/store/authStore'
import type { AuctionStatus } from '@/types'
import { formatCurrency } from '@/utils'
import { PestanasSeccion } from '@/components/layout/pestanas-seccion'
import { PESTANAS_TIENDA } from '@/constants/secciones'

const TABS: { label: string; value: AuctionStatus }[] = (['ACTIVA', 'CERRADA', 'CANCELADA'] as const).map(
  (value) => ({ label: AUCTION_STATUS[value].plural, value }),
)

export default function AuctionsPage() {
  const [activeTab, setActiveTab] = useState<AuctionStatus>('ACTIVA')
  const user = useAuthStore((s) => s.user)

  const { data, isLoading } = useQuery({
    queryKey: ['auctions', activeTab],
    queryFn: () => getAuctions({ status: activeTab, page_size: 20 }),
    staleTime: 30 * 1000,
  })

  const auctions = Array.isArray(data) ? data : (data?.results ?? [])

  return (
    <div className="min-h-screen pt-16">
      <PestanasSeccion etiqueta="Tienda y subastas" pestanas={PESTANAS_TIENDA} />
      <PageShell
        eyebrow="Subastas en vivo"
        accent="oro"
        title="Subastas"
        subtitle="Compite en tiempo real por obras únicas de artistas nariñenses"
        actions={
          user ? (
            <div className="flex flex-wrap gap-2">
              <Button asChild variant="outline">
                <Link to={ROUTES.AUCTION_HISTORY}>Mi historial</Link>
              </Button>
              {user.role === ROLE.artist && (
                <Button asChild variant="gold">
                  <Link to={ROUTES.AUCTION_NEW}>Abrir subasta</Link>
                </Button>
              )}
            </div>
          ) : undefined
        }
      />

      <div className="mx-auto max-w-6xl px-6 py-8">
        {/* Tabs */}
        <div className="flex gap-2 mb-8 border-b border-border">
          {TABS.map((tab) => (
            <button
              key={tab.value}
              onClick={() => setActiveTab(tab.value)}
              className={`px-4 py-2 font-body text-sm font-medium transition-colors border-b-2 -mb-px ${
                activeTab === tab.value
                  ? 'border-oro text-oro'
                  : 'border-transparent text-text-muted hover:text-text-primary'
              }`}
            >
              {tab.label}
            </button>
          ))}
        </div>

        {isLoading ? (
          <div className="grid grid-cols-1 sm:grid-cols-2 lg:grid-cols-3 gap-6">
            {Array.from({ length: 6 }).map((_, i) => (
              <div key={i} className="rounded-card border border-border bg-bg-card animate-pulse h-64" />
            ))}
          </div>
        ) : auctions.length === 0 ? (
          <div className="flex flex-col items-center gap-3 py-24 text-text-muted">
            <Gavel size={40} className="opacity-30" />
            <p className="font-body text-sm">No hay subastas {activeTab === 'ACTIVA' ? 'activas' : activeTab === 'CERRADA' ? 'finalizadas' : 'canceladas'} en este momento.</p>
          </div>
        ) : (
          <div className="grid grid-cols-1 sm:grid-cols-2 lg:grid-cols-3 gap-6">
            {auctions.map((auction) => (
              <Link
                key={auction.id}
                to={ROUTES.AUCTION_DETAIL(auction.id)}
                className="no-underline"
              >
                <Card className="p-0 overflow-hidden hover:shadow-card transition-shadow cursor-pointer group">
                  {/* La obra que se subasta: foto, título y artista (antes la tarjeta solo traía precios) */}
                  <div className="aspect-[4/3] overflow-hidden bg-bg-subtle">
                    <ArtworkImage
                      src={auction.artwork_image_url}
                      alt={auction.artwork_title ?? 'Obra en subasta'}
                      accent="oro"
                      width={600}
                      sizes="(min-width: 1024px) 33vw, (min-width: 640px) 50vw, 100vw"
                      className="transition-transform duration-300 group-hover:scale-[1.03]"
                    />
                  </div>
                  <div className="p-5">
                    <div className="flex items-start justify-between mb-3">
                      <Badge
                        variant={
                          auction.status === 'ACTIVA'
                            ? 'tomate'
                            : auction.status === 'CERRADA'
                              ? 'oro'
                              : 'secondary'
                        }
                      >
                        {auctionStatus(auction.status).label}
                      </Badge>
                      <Gavel size={18} className="text-text-muted group-hover:text-oro transition-colors" />
                    </div>

                    <div className="mb-4 min-w-0">
                      <h2 className="truncate font-display font-bold text-text-primary text-[17px]">
                        {auction.artwork_title || 'Obra sin título'}
                      </h2>
                      {auction.artist_name && (
                        <p className="truncate font-body text-sm text-text-muted">de {auction.artist_name}</p>
                      )}
                    </div>

                    <div className="mb-4">
                      <p className="font-body text-[11px] uppercase tracking-widest text-text-muted mb-1">
                        Precio base
                      </p>
                      <p className="font-display font-bold text-text-primary text-[18px]">
                        {formatCurrency(parseFloat(auction.base_price))}
                      </p>
                    </div>

                    <div className="mb-4">
                      <p className="font-body text-[11px] uppercase tracking-widest text-text-muted mb-1">
                        Puja actual
                      </p>
                      <p className="font-display font-bold text-oro text-[22px]">
                        {formatCurrency(parseFloat(auction.current_price))}
                      </p>
                    </div>

                    {auction.status === 'ACTIVA' && (
                      <div className="flex items-center gap-1.5 text-text-muted">
                        <Clock size={14} />
                        <span className="font-body text-[12px]">
                          Cierra{' '}
                          {formatDistanceToNow(new Date(auction.ends_at), {
                            addSuffix: true,
                            locale: es,
                          })}
                        </span>
                      </div>
                    )}
                  </div>
                </Card>
              </Link>
            ))}
          </div>
        )}
      </div>
    </div>
  )
}
