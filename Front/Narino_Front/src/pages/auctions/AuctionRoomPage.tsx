import { useState, useCallback } from 'react'
import type { ReactNode } from 'react'
import { useParams, Link, useLocation, useNavigate } from 'react-router-dom'
import { useQuery, useMutation, useQueryClient } from '@tanstack/react-query'
import { Gavel, Clock, ArrowLeft, TrendingUp, Pencil } from 'lucide-react'
import { formatDistanceToNow, format } from 'date-fns'
import { es } from 'date-fns/locale'
import axios from 'axios'
import { toast } from 'sonner'
import { deleteAuction, getAuctionBids, getAuctionById, placeBid } from '@/api/auctions.api'
import { useAuctionSocket } from '@/services/auctionSocket'
import type { AuctionSocketEvent } from '@/services/auctionSocket'
import { Button } from '@/components/ui/button'
import { Badge } from '@/components/ui/badge'
import { ConfirmDialog } from '@/components/ui/confirm-dialog'
import { ArtworkImage } from '@/components/artworks/artwork-image'
import { AuctionRoomSkeleton } from '@/components/layout/skeletons/auction-room-skeleton'
import { useAuthStore } from '@/store/authStore'
import { auctionStatus } from '@/constants/labels'
import { MONTO } from '@/constants/limites'
import { ROUTES } from '@/constants/routes'
import { TEXTOS_SUBASTA } from '@/constants/textos-subasta'
import { formatCurrency } from '@/utils'
import { pujaMinima } from '@/utils/pujaMinima'
import { getApiErrorMessage } from '@/utils/apiError'
import { useEsAdmin } from '@/hooks/useEsAdmin'

/** Aviso de una línea sobre el estado de la subasta. */
function Notice({ children }: { children: ReactNode }) {
  return (
    <div className="rounded-card border border-border bg-bg-card p-5">
      <p className="font-body text-sm text-text-muted">{children}</p>
    </div>
  )
}

export default function AuctionRoomPage() {
  const { id } = useParams<{ id: string }>()
  const location = useLocation()
  const isAuthenticated = useAuthStore((s) => s.isAuthenticated)
  // V-0035: el administrador modera la subasta, no puja
  const esAdmin = useEsAdmin()
  const userId = useAuthStore((s) => s.user?.id)
  // Pujas bloqueadas por dos subastas ganadas sin pagar (#508): lo dice /users/me o, si llegó después, el 403 de la API
  const blockedAtLogin = useAuthStore((s) => Boolean(s.user?.bids_blocked))
  const [blockedNow, setBlockedNow] = useState(false)
  const bidsBlocked = blockedAtLogin || blockedNow
  const navigate = useNavigate()
  const queryClient = useQueryClient()
  const [confirmCancel, setConfirmCancel] = useState(false)

  // Precio recibido por WebSocket; mientras no llegue nada se usa el de la API.
  const [livePrice, setLivePrice] = useState<number | null>(null)
  const [bidAmount, setBidAmount] = useState('')
  const [wsConnected, setWsConnected] = useState(false)

  const { data: auction, isLoading, isError } = useQuery({
    queryKey: ['auction', id],
    queryFn: () => getAuctionById(id!),
    enabled: Boolean(id),
  })

  // Historial de pujas del servidor (con el nombre visible y si la puja es mía). Cada puja que llega por
  // el WebSocket lo vuelve a pedir: la lista nunca duplica ni pierde pujas.
  const bidsQuery = useQuery({
    queryKey: ['auction-bids', id],
    queryFn: () => getAuctionBids(id!),
    enabled: Boolean(id),
  })

  const currentPrice = livePrice ?? (auction ? parseFloat(auction.current_price) : null)

  const handleSocketEvent = useCallback((event: AuctionSocketEvent) => {
    switch (event.type) {
      case 'connected':
        setWsConnected(true)
        break
      case 'snapshot':
        setLivePrice(parseFloat(event.current_price))
        break
      case 'bid_placed':
        setLivePrice(parseFloat(event.current_price))
        queryClient.invalidateQueries({ queryKey: ['auction-bids', id] })
        // La lista de subastas muestra el precio actual: al volver, ya está al día (V-0032)
        queryClient.invalidateQueries({ queryKey: ['auctions'] })
        toast.success(`Nueva puja: ${formatCurrency(parseFloat(event.amount))}`)
        break
      case 'auction_closed':
        toast.info('La subasta ha finalizado.')
        break
    }
  }, [queryClient, id])

  useAuctionSocket(
    id,
    handleSocketEvent,
    auction?.status === 'ACTIVA',
  )

  const bidMutation = useMutation({
    mutationFn: () => placeBid(id!, parseFloat(bidAmount)),
    onSuccess: () => {
      toast.success('Puja registrada exitosamente')
      setBidAmount('')
      // El precio de la sala no depende de que el socket esté conectado, y la lista queda al día (V-0032)
      queryClient.invalidateQueries({ queryKey: ['auction', id] })
      queryClient.invalidateQueries({ queryKey: ['auction-bids', id] })
      queryClient.invalidateQueries({ queryKey: ['auction-history'] })
      queryClient.invalidateQueries({ queryKey: ['auctions'] })
    },
    onError: (error) => {
      if (axios.isAxiosError(error) && error.response?.status === 403 && error.response.data?.code === 'bids_blocked') {
        setBlockedNow(true)
        toast.error(TEXTOS_SUBASTA.pujasBloqueadas)
        return
      }
      toast.error('No se pudo registrar la puja. Verifica el monto.')
    },
  })

  // Cancelar (borrar) una subasta en revisión: la obra sigue disponible.
  const cancelMutation = useMutation({
    mutationFn: () => deleteAuction(id!),
    onSuccess: () => {
      queryClient.invalidateQueries({ queryKey: ['auctions'] })
      queryClient.invalidateQueries({ queryKey: ['auction-history'] })
      toast.success('Subasta cancelada.')
      navigate(ROUTES.AUCTIONS)
    },
    onError: (error) => {
      setConfirmCancel(false)
      toast.error(getApiErrorMessage(error))
    },
  })

  // HU-27: cada puja sube al menos el incremento sobre el precio actual; se recalcula con cada puja en vivo
  const incrementoPct = parseFloat(auction?.min_increment_pct ?? '0')
  const minBid = currentPrice ? pujaMinima(currentPrice, incrementoPct) : 0

  // El backend no guarda más de 10 dígitos enteros: se avisa con el mismo texto que la app y no se envía.
  function pujar() {
    if (parseFloat(bidAmount) > MONTO.maximo) {
      toast.error(MONTO.mensajePujaMaxima)
      return
    }
    bidMutation.mutate()
  }

  if (isLoading) return <AuctionRoomSkeleton label="Entrando a la sala de subasta…" />

  if (isError || !auction) {
    return (
      <div className="min-h-screen pt-24 flex flex-col items-center gap-4">
        <p className="text-text-muted font-body">No se encontró esta subasta.</p>
        <Link to={ROUTES.AUCTIONS} className="text-oro hover:underline font-body text-sm">
          ← Volver a subastas
        </Link>
      </div>
    )
  }

  const displayPrice = livePrice ?? parseFloat(auction.current_price)
  const isActive = auction.status === 'ACTIVA'
  const isSeller = Boolean(userId) && auction.seller === userId
  const notStarted = isActive && new Date(auction.starts_at).getTime() > Date.now()
  const canBid = isActive && !notStarted && !isSeller
  const bids = (bidsQuery.data ?? []).slice(0, 20)

  return (
    <div className="min-h-screen pt-16">
      <div className="mx-auto max-w-5xl px-6 py-8">
        {/* Breadcrumb */}
        <Link
          to={ROUTES.AUCTIONS}
          className="inline-flex items-center gap-1.5 text-text-muted hover:text-oro font-body text-sm no-underline transition-colors mb-6"
        >
          <ArrowLeft size={14} /> Subastas
        </Link>

        {/* Header: qué obra se subasta y de quién */}
        <h1 className="font-display font-black text-text-primary text-[28px] leading-tight">
          {auction.artwork_title || 'Obra sin título'}
        </h1>
        {auction.artist_name && (
          <p className="font-body text-text-muted mt-1">de {auction.artist_name}</p>
        )}
        <div className="flex flex-wrap items-center gap-3 mt-3 mb-6">
          <Badge variant={isActive ? 'tomate' : 'oro'}>
            {auctionStatus(auction.status).label}
          </Badge>
          {wsConnected && isActive && (
            <span className="flex items-center gap-1.5 font-body text-[12px] font-semibold text-tomate">
              <span className="w-2 h-2 rounded-full bg-tomate-fill motion-safe:animate-pulse" />
              En tiempo real
            </span>
          )}
        </div>

        <div className="grid grid-cols-1 lg:grid-cols-3 gap-8">
          {/* Panel principal */}
          <div className="lg:col-span-2 space-y-6">

            {/* Precio actual */}
            <div className="rounded-card border border-border bg-bg-card p-8 text-center">
              <p className="font-body text-[11px] uppercase tracking-widest text-text-muted mb-2">
                Puja actual
              </p>
              <p className="font-display font-black text-oro" style={{ fontSize: '48px' }}>
                {formatCurrency(displayPrice)}
              </p>
              <p className="font-body text-text-muted text-sm mt-1">
                Precio base: {formatCurrency(parseFloat(auction.base_price))}
              </p>
            </div>

            {auction.status === 'PENDIENTE' &&
              (isSeller ? (
                <div className="rounded-card border border-border bg-bg-card p-5 space-y-4">
                  <p className="font-body text-sm text-text-muted">
                    Tu subasta está en revisión. Un administrador la aprobará antes de que salga en vivo.
                  </p>
                  <div className="flex flex-wrap gap-3">
                    <Button asChild variant="primary" className="gap-2">
                      <Link to={ROUTES.AUCTION_EDIT(auction.id)}>
                        <Pencil size={16} aria-hidden /> Editar
                      </Link>
                    </Button>
                    <Button variant="outline" onClick={() => setConfirmCancel(true)}>
                      Cancelar subasta
                    </Button>
                  </div>
                </div>
              ) : (
                <Notice>Esta subasta aún no ha sido aprobada.</Notice>
              ))}
            {auction.status === 'CANCELADA' && <Notice>Esta subasta fue cancelada.</Notice>}
            {notStarted && (
              <Notice>
                Las pujas se abren el{' '}
                {format(new Date(auction.starts_at), "d 'de' MMMM 'a las' HH:mm", { locale: es })}.
              </Notice>
            )}
            {isActive && !notStarted && isSeller && (
              <Notice>Es tu subasta: puedes seguir las pujas en vivo, pero no pujar.</Notice>
            )}

            {/* Formulario de puja */}
            {canBid && isAuthenticated && !esAdmin && (
              <div className="rounded-card border border-border bg-bg-card p-6 space-y-4">
                <h3 className="font-display font-bold text-text-primary text-[18px]">
                  Hacer una puja
                </h3>
                <p className="font-body text-text-muted text-sm">
                  Puja mínima: {formatCurrency(minBid)}
                  {incrementoPct > 0 && ` (cada puja sube al menos ${incrementoPct} % sobre el precio actual)`}
                </p>
                <p className="font-body text-text-muted text-sm">{TEXTOS_SUBASTA.reglaDePago}</p>
                {bidsBlocked && (
                  <p role="alert" className="rounded-md border border-tomate/40 bg-tomate-tint px-3 py-2 text-sm font-medium text-tomate">
                    {TEXTOS_SUBASTA.pujasBloqueadas}
                  </p>
                )}
                <div className="flex flex-col gap-3 sm:flex-row">
                  <input
                    type="number"
                    disabled={bidsBlocked}
                    min={minBid}
                    max={MONTO.maximo}
                    step={1000}
                    value={bidAmount}
                    onChange={(e) => setBidAmount(e.target.value)}
                    placeholder={`Ej: ${formatCurrency(minBid + 50000)}`}
                    className="min-w-0 flex-1 rounded-input border border-border-strong bg-bg-card px-4 py-2.5 font-body text-[15px] text-text-primary placeholder:text-text-muted focus:outline-none focus:border-azul focus:ring-2 focus:ring-azul/25"
                  />
                  <Button
                    variant="primary"
                    onClick={pujar}
                    disabled={
                      bidsBlocked ||
                      bidMutation.isPending ||
                      !bidAmount ||
                      parseFloat(bidAmount) < minBid
                    }
                    className="gap-2"
                  >
                    <Gavel size={16} />
                    Pujar
                  </Button>
                </div>
              </div>
            )}

            {canBid && !isAuthenticated && (
              <div className="rounded-card border border-border bg-bg-card p-6 text-center">
                <p className="font-body text-text-muted text-sm mb-3">
                  Debes iniciar sesión para hacer una puja.
                </p>
                <p className="font-body text-text-muted text-sm mb-3">{TEXTOS_SUBASTA.reglaDePago}</p>
                {/* Al entrar, el login la devuelve a esta sala */}
                <Button asChild variant="primary">
                  <Link to={ROUTES.LOGIN} state={{ from: location.pathname }}>
                    Iniciar sesión
                  </Link>
                </Button>
              </div>
            )}

            {/* Historial de pujas */}
            {bids.length > 0 && (
              <div className="rounded-card border border-border bg-bg-card p-6">
                <h3 className="font-display font-bold text-text-primary text-[16px] mb-4 flex items-center gap-2">
                  <TrendingUp size={18} className="text-oro" />
                  Pujas recientes
                </h3>
                <div className="space-y-2">
                  {bids.map((bid, i) => (
                    <div
                      key={bid.id}
                      className={`flex items-center justify-between gap-3 py-2 border-b border-border last:border-0 ${i === 0 ? 'text-oro' : 'text-text-muted'}`}
                    >
                      <span className="font-body text-sm font-semibold">
                        {formatCurrency(bid.amount)}
                      </span>
                      <span className="min-w-0 flex-1 truncate font-body text-[12px]">
                        {bid.is_mine ? 'Tú' : bid.bidder_name}
                      </span>
                      <span className="font-body text-[12px]">
                        {format(new Date(bid.created_at), 'HH:mm:ss')}
                      </span>
                    </div>
                  ))}
                </div>
              </div>
            )}
          </div>

          {/* Panel lateral */}
          <div className="space-y-4">
            <div className="overflow-hidden rounded-card border border-border bg-bg-card">
              <div className="aspect-[4/3] bg-bg-subtle">
                <ArtworkImage
                  src={auction.artwork_image_url}
                  alt={auction.artwork_title ?? 'Obra en subasta'}
                  accent="oro"
                  width={800}
                  priority
                />
              </div>
              <div className="p-4">
                <Link
                  to={ROUTES.ARTWORK_DETAIL(auction.artwork)}
                  className="font-body text-sm font-semibold text-oro hover:underline"
                >
                  Ver la obra
                </Link>
              </div>
            </div>

            {isActive && (
              <div className="rounded-card border border-border bg-bg-card p-5">
                <div className="flex items-center gap-2 mb-2">
                  <Clock size={16} className="text-oro" />
                  <p className="font-body font-semibold text-text-primary text-sm">
                    Tiempo restante
                  </p>
                </div>
                <p className="font-body text-text-muted text-sm">
                  Cierra{' '}
                  {formatDistanceToNow(new Date(auction.ends_at), {
                    addSuffix: true,
                    locale: es,
                  })}
                </p>
                <p className="font-body text-[11px] text-text-muted mt-1">
                  {format(new Date(auction.ends_at), "d MMM yyyy, HH:mm", { locale: es })}
                </p>
              </div>
            )}

            <div className="rounded-card border border-border bg-bg-card p-5 space-y-3">
              <p className="font-body font-semibold text-text-primary text-sm">Detalles</p>
              <div>
                <p className="font-body text-[11px] uppercase tracking-widest text-text-muted mb-0.5">Inicio</p>
                <p className="font-body text-sm text-text-primary">
                  {format(new Date(auction.starts_at), "d MMM yyyy, HH:mm", { locale: es })}
                </p>
              </div>
              <div>
                <p className="font-body text-[11px] uppercase tracking-widest text-text-muted mb-0.5">Fin</p>
                <p className="font-body text-sm text-text-primary">
                  {format(new Date(auction.ends_at), "d MMM yyyy, HH:mm", { locale: es })}
                </p>
              </div>
            </div>
          </div>
        </div>
      </div>
      <ConfirmDialog
        open={confirmCancel}
        title="¿Cancelar esta subasta?"
        description="Se borra de la lista y tu obra sigue disponible. Después puedes abrir otra subasta cuando quieras."
        confirmLabel="Sí, cancelar"
        cancelLabel="Mantenerla"
        tone="danger"
        isPending={cancelMutation.isPending}
        onConfirm={() => cancelMutation.mutate()}
        onCancel={() => setConfirmCancel(false)}
      />
    </div>
  )
}
