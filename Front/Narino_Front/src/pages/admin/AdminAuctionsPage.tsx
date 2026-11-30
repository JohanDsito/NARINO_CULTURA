import { useMutation, useQuery, useQueryClient } from '@tanstack/react-query'
import { format } from 'date-fns'
import { es } from 'date-fns/locale'
import { CheckCircle, Gavel, XCircle } from 'lucide-react'
import { toast } from 'sonner'

import { approveAuction, rejectAuction } from '@/api/admin.api'
import { getAuctions } from '@/api/auctions.api'
import { PageShell } from '@/components/layout/page-shell'
import { Button } from '@/components/ui/button'
import { Card, CardContent } from '@/components/ui/card'
import { formatCurrency } from '@/utils'
import { getApiErrorMessage } from '@/utils/apiError'

const formatDate = (iso: string) => (iso ? format(new Date(iso), 'd MMM yyyy, HH:mm', { locale: es }) : '—')

export default function AdminAuctionsPage() {
  const queryClient = useQueryClient()

  const { data, isLoading } = useQuery({
    queryKey: ['admin-pending-auctions'],
    queryFn: () => getAuctions({ status: 'PENDIENTE' }),
    staleTime: 0,
    refetchInterval: 30_000,
  })
  const pendingAuctions = Array.isArray(data) ? data : (data?.results ?? [])

  const approveMutation = useMutation({
    mutationFn: approveAuction,
    onSuccess: async () => {
      await queryClient.invalidateQueries({ queryKey: ['admin-pending-auctions'] })
      toast.success('Subasta aprobada y activa.')
    },
    onError: (error) => toast.error(getApiErrorMessage(error)),
  })

  const rejectMutation = useMutation({
    mutationFn: rejectAuction,
    onSuccess: async () => {
      await queryClient.invalidateQueries({ queryKey: ['admin-pending-auctions'] })
      toast.success('Subasta rechazada; se avisó al vendedor.')
    },
    onError: (error) => toast.error(getApiErrorMessage(error)),
  })

  const handleReject = (id: string, title: string) => {
    if (!window.confirm(`¿Rechazar la subasta de "${title}"? Se cancelará y se avisará al vendedor.`)) return
    rejectMutation.mutate(id)
  }

  const isBusy = approveMutation.isPending || rejectMutation.isPending

  return (
    <div className="min-h-screen pt-16">
      <PageShell title="Gestión de Subastas" subtitle="Aprueba o rechaza las subastas propuestas por los artistas" />

      <main className="mx-auto max-w-6xl space-y-10 px-6 py-8">
        <section>
          <div className="mb-4 flex items-center gap-2">
            <Gavel size={18} className="text-oro" />
            <h2 className="text-lg font-semibold text-text-primary">Subastas pendientes de aprobación</h2>
            {pendingAuctions.length > 0 && (
              <span className="flex h-5 min-w-5 items-center justify-center rounded-full bg-oro-fill px-1.5 text-[10px] font-bold text-on-oro">
                {pendingAuctions.length}
              </span>
            )}
          </div>

          {isLoading ? (
            <div className="space-y-3">
              {Array.from({ length: 3 }).map((_, i) => (
                <div key={i} className="h-24 animate-pulse rounded-xl border border-border bg-bg-subtle" />
              ))}
            </div>
          ) : pendingAuctions.length === 0 ? (
            <Card>
              <CardContent className="flex flex-col items-center gap-3 py-12 text-center">
                <CheckCircle size={36} className="text-verde opacity-60" />
                <p className="font-medium text-text-primary">Todo al día</p>
                <p className="text-sm text-text-secondary">No hay subastas pendientes de aprobación.</p>
              </CardContent>
            </Card>
          ) : (
            <div className="space-y-3">
              {pendingAuctions.map((auction) => {
                const title = auction.artwork_title ?? 'Obra sin título'
                return (
                  <Card key={auction.id}>
                    <CardContent className="flex flex-col gap-4 p-4 sm:flex-row sm:items-center">
                      {auction.artwork_image_url && (
                        <img
                          src={auction.artwork_image_url}
                          alt={title}
                          className="h-20 w-20 flex-none rounded-lg object-cover sm:h-16 sm:w-16"
                        />
                      )}

                      <div className="min-w-0 flex-1 space-y-1">
                        <p className="font-semibold text-text-primary">{title}</p>
                        <div className="flex flex-wrap gap-3 text-xs text-text-secondary">
                          <span>Por: {auction.artist_name ?? '—'}</span>
                          <span>Precio base: {formatCurrency(auction.base_price)}</span>
                        </div>
                        <p className="text-xs text-text-secondary">
                          {formatDate(auction.starts_at)} → {formatDate(auction.ends_at)}
                        </p>
                      </div>

                      <div className="flex flex-none items-center gap-2">
                        <Button
                          size="sm"
                          className="gap-1.5 bg-verde-fill text-on-verde hover:bg-verde-fill/90"
                          disabled={isBusy}
                          onClick={() => approveMutation.mutate(auction.id)}
                        >
                          <CheckCircle size={13} />
                          Aprobar
                        </Button>
                        <Button
                          variant="outline"
                          size="sm"
                          className="gap-1.5 border-error/40 text-error hover:bg-error/10"
                          disabled={isBusy}
                          onClick={() => handleReject(auction.id, title)}
                        >
                          <XCircle size={13} />
                          Rechazar
                        </Button>
                      </div>
                    </CardContent>
                  </Card>
                )
              })}
            </div>
          )}
        </section>
      </main>
    </div>
  )
}
