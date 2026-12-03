import { useState } from 'react'
import { Link } from 'react-router-dom'
import { useMutation, useQuery, useQueryClient } from '@tanstack/react-query'
import { format } from 'date-fns'
import { es } from 'date-fns/locale'
import { CheckCircle, ExternalLink, Gavel, XCircle } from 'lucide-react'
import { toast } from 'sonner'

import { approveAuction, rejectAuction } from '@/api/admin.api'
import { getAuctions } from '@/api/auctions.api'
import { AdminPageHeader } from '@/components/admin/admin-page-header'
import { FiltroSegmentado } from '@/components/admin/filtro-segmentado'
import { subastasPendientes } from '@/components/admin/pendientes'
import { Button } from '@/components/ui/button'
import { Card, CardContent } from '@/components/ui/card'
import { ConfirmDialog } from '@/components/ui/confirm-dialog'
import { auctionStatus } from '@/constants/labels'
import type { Auction, AuctionStatus } from '@/types'
import { formatCurrency } from '@/utils'
import { getApiErrorMessage } from '@/utils/apiError'

const formatDate = (iso: string) => (iso ? format(new Date(iso), 'd MMM yyyy, HH:mm', { locale: es }) : '—')
const tituloDe = (auction: Auction) => auction.artwork_title ?? 'Obra sin título'
const ESTADOS: AuctionStatus[] = ['PENDIENTE', 'ACTIVA', 'CERRADA', 'CANCELADA']

/**
 * Subastas del panel: la cola de aprobación y, en las otras pestañas, las que están en curso, finalizadas o
 * canceladas (el backend le muestra todas al administrador), para supervisarlas sin salir del panel.
 */
export default function AdminAuctionsPage() {
  const queryClient = useQueryClient()
  const [estado, setEstado] = useState<AuctionStatus>('PENDIENTE')
  const [rechazo, setRechazo] = useState<Auction | null>(null)

  const pendientes = useQuery(subastasPendientes)
  const otras = useQuery({
    queryKey: ['admin-auctions', estado],
    queryFn: async (): Promise<Auction[]> => {
      const data = await getAuctions({ status: estado })
      return Array.isArray(data) ? data : data.results
    },
    enabled: estado !== 'PENDIENTE',
    staleTime: 30_000,
  })
  const { data: auctions = [], isLoading } = estado === 'PENDIENTE' ? pendientes : otras
  const enRevision = estado === 'PENDIENTE'

  const refrescar = async () => {
    await queryClient.invalidateQueries({ queryKey: ['admin-pending-auctions'] })
    await queryClient.invalidateQueries({ queryKey: ['admin-auctions'] })
  }

  const approveMutation = useMutation({
    mutationFn: approveAuction,
    onSuccess: async () => {
      await refrescar()
      toast.success('Subasta aprobada y activa.')
    },
    onError: (error) => toast.error(getApiErrorMessage(error)),
  })

  const rejectMutation = useMutation({
    mutationFn: rejectAuction,
    onSuccess: async () => {
      await refrescar()
      toast.success('Subasta rechazada; se avisó al vendedor.')
    },
    onError: (error) => toast.error(getApiErrorMessage(error)),
    onSettled: () => setRechazo(null),
  })

  const isBusy = approveMutation.isPending || rejectMutation.isPending

  return (
    <>
      <AdminPageHeader title="Subastas" subtitle="Aprueba las que proponen los artistas y sigue las que están en curso" />

      <FiltroSegmentado
        etiqueta="Estado"
        className="mb-5"
        valor={estado}
        onChange={setEstado}
        opciones={ESTADOS.map((valor) => ({
          valor,
          etiqueta: auctionStatus(valor).plural,
          cuenta: valor === 'PENDIENTE' ? (pendientes.data?.length ?? 0) : undefined,
        }))}
      />

      {isLoading ? (
        <div className="space-y-3">
          {Array.from({ length: 3 }).map((_, i) => (
            <div key={i} className="h-24 animate-pulse rounded-xl border border-border bg-bg-subtle" />
          ))}
        </div>
      ) : auctions.length === 0 ? (
        <Card className="p-0 md:p-0">
          <CardContent className="flex flex-col items-center gap-3 py-12 text-center">
            {enRevision ? (
              <CheckCircle size={36} className="text-verde opacity-60" aria-hidden />
            ) : (
              <Gavel size={36} className="text-oro opacity-40" aria-hidden />
            )}
            {enRevision && <p className="font-medium text-text-primary">Todo al día</p>}
            <p className="text-sm text-text-secondary">
              {enRevision
                ? 'No hay subastas pendientes de aprobación.'
                : `No hay subastas ${auctionStatus(estado).plural.toLowerCase()}.`}
            </p>
          </CardContent>
        </Card>
      ) : (
        <ul className="space-y-3">
          {auctions.map((auction) => (
            <li key={auction.id}>
              <Card className="p-0 md:p-0">
                <CardContent className="flex flex-col gap-4 p-4 sm:flex-row sm:items-center">
                  {auction.artwork_image_url && (
                    <img
                      src={auction.artwork_image_url}
                      alt={tituloDe(auction)}
                      className="h-20 w-20 flex-none rounded-lg object-cover sm:h-16 sm:w-16"
                    />
                  )}

                  <div className="min-w-0 flex-1 space-y-1">
                    <p className="font-semibold text-text-primary">{tituloDe(auction)}</p>
                    <div className="flex flex-wrap gap-x-3 gap-y-1 text-xs text-text-secondary">
                      <span>Por: {auction.artist_name ?? '—'}</span>
                      <span>Precio base: {formatCurrency(auction.base_price)}</span>
                      {!enRevision && (
                        <>
                          <span>
                            {estado === 'ACTIVA' ? 'Va en' : 'Cerró en'}: {formatCurrency(auction.current_price)}
                          </span>
                          <span>
                            {auction.bids_count ?? 0} puja{auction.bids_count === 1 ? '' : 's'}
                          </span>
                        </>
                      )}
                    </div>
                    <p className="text-xs text-text-secondary">
                      {formatDate(auction.starts_at)} → {formatDate(auction.ends_at)}
                    </p>
                  </div>

                  <div className="flex flex-none items-center gap-2">
                    {enRevision ? (
                      <>
                        <Button
                          size="sm"
                          className="gap-1.5 bg-verde-fill text-on-verde hover:bg-verde-fill/90"
                          disabled={isBusy}
                          onClick={() => approveMutation.mutate(auction.id)}
                        >
                          <CheckCircle size={13} aria-hidden />
                          Aprobar
                        </Button>
                        <Button
                          variant="outline"
                          size="sm"
                          className="gap-1.5 border-error/40 text-error hover:bg-error/10"
                          disabled={isBusy}
                          onClick={() => setRechazo(auction)}
                        >
                          <XCircle size={13} aria-hidden />
                          Rechazar
                        </Button>
                      </>
                    ) : (
                      <Button asChild variant="outline" size="sm" className="gap-1.5">
                        <Link to={`/auctions/${auction.id}`}>
                          <ExternalLink size={13} aria-hidden />
                          Ver sala
                        </Link>
                      </Button>
                    )}
                  </div>
                </CardContent>
              </Card>
            </li>
          ))}
        </ul>
      )}

      <ConfirmDialog
        open={rechazo !== null}
        title="Rechazar subasta"
        description={
          rechazo && (
            <p>
              ¿Rechazar la subasta de <strong>{tituloDe(rechazo)}</strong>? Se cancelará y se avisará al vendedor.
            </p>
          )
        }
        confirmLabel={rejectMutation.isPending ? 'Guardando…' : 'Rechazar'}
        tone="danger"
        isPending={rejectMutation.isPending}
        onConfirm={() => rejectMutation.mutate(rechazo!.id)}
        onCancel={() => setRechazo(null)}
      />
    </>
  )
}
