import { useState } from 'react'
import { useQuery, useMutation, useQueryClient } from '@tanstack/react-query'
import { CheckCircle, XCircle, Eye, Trash2 } from 'lucide-react'
import { toast } from 'sonner'
import { deleteAdminArtwork, getAllArtworks, markPilotTestArtwork, moderateArtwork, type PendingArtwork } from '@/api/admin.api'
import { Button } from '@/components/ui/button'
import { Badge } from '@/components/ui/badge'
import { Label } from '@/components/ui/label'
import { Textarea } from '@/components/ui/textarea'
import { ConfirmDialog } from '@/components/ui/confirm-dialog'
import { AdminPageHeader } from '@/components/admin/admin-page-header'
import { ArtistasSinDatosParaVender } from '@/components/admin/artistas-sin-datos-para-vender'
import { FiltroSegmentado } from '@/components/admin/filtro-segmentado'
import { obrasPendientes } from '@/components/admin/pendientes'
import type { Artwork } from '@/types'
import { OBRA_DE_PRUEBA, artworkStatus } from '@/constants/labels'
import { getServerDetail } from '@/utils/apiError'

// Las pendientes vienen de una vista resumida (sin imagen, categoría ni estado)
type Obra = Artwork | PendingArtwork

/** Lo que el administrador está por confirmar: rechazar (con el motivo que le llega al artista) o eliminar. */
type Accion = { tipo: 'rechazar'; obra: Obra } | { tipo: 'eliminar'; obra: Obra }

const MOTIVO_POR_DEFECTO = 'No cumple los requisitos'

function ArtworkRow({
  artwork,
  onDelete,
  onApprove,
  onReject,
  onPilotTest,
  isPending,
}: {
  artwork: Obra
  onDelete: (artwork: Obra) => void
  onApprove?: (artwork: Obra) => void
  onReject?: (artwork: Obra) => void
  /** Marca o desmarca la obra de prueba del piloto (V-0036): solo en «Todas». */
  onPilotTest?: (artwork: Artwork) => void
  isPending: boolean
}) {
  const full = 'status' in artwork ? artwork : null
  const mainImage = full ? full.main_image_url || full.images?.[0]?.image_url || '' : ''
  const status = full?.status ?? 'INACTIVA'
  return (
    <li className="flex flex-col gap-4 rounded-card border border-border bg-bg-card p-4 sm:flex-row sm:items-center">
      <div className="flex min-w-0 flex-1 items-center gap-4">
        {mainImage && (
          <img src={mainImage} alt={artwork.title} className="h-16 w-16 flex-none rounded-md object-cover" />
        )}
        <div className="min-w-0 flex-1">
          <p className="truncate text-sm font-semibold text-text-primary">{artwork.title}</p>
          {full?.category_detail && <p className="text-[12px] text-text-muted">{full.category_detail.name}</p>}
          {!full && 'artist_slug' in artwork && <p className="text-[12px] text-text-muted">{artwork.artist_slug}</p>}
          <div className="mt-1 flex flex-wrap gap-1">
            <Badge variant={artworkStatus(status).variant} className="text-[10px]">
              {artworkStatus(status).label}
            </Badge>
            {full?.is_pilot_test && (
              <Badge variant="oro" className="text-[10px]">
                {OBRA_DE_PRUEBA}
              </Badge>
            )}
          </div>
        </div>
      </div>
      <div className="flex flex-none flex-wrap gap-2">
        <Button asChild variant="outline" size="sm" className="gap-1.5">
          <a href={`/artworks/${artwork.id}`} target="_blank" rel="noopener noreferrer">
            <Eye size={14} aria-hidden />
            Ver
          </a>
        </Button>
        {onApprove && (
          <Button
            size="sm"
            className="gap-1.5 bg-verde-fill text-on-verde hover:bg-verde-fill/90"
            disabled={isPending}
            onClick={() => onApprove(artwork)}
          >
            <CheckCircle size={14} aria-hidden />
            Aprobar
          </Button>
        )}
        {onPilotTest && full && (
          <Button variant="outline" size="sm" disabled={isPending} onClick={() => onPilotTest(full)}>
            {full.is_pilot_test ? 'Quitar de prueba' : 'Marcar como obra de prueba'}
          </Button>
        )}
        {onReject && (
          <Button
            variant="outline"
            size="sm"
            className="gap-1.5 border-error/40 text-error hover:bg-error/10"
            disabled={isPending}
            onClick={() => onReject(artwork)}
          >
            <XCircle size={14} aria-hidden />
            Rechazar
          </Button>
        )}
        <Button
          variant="ghost"
          size="sm"
          className="gap-1.5 text-error hover:bg-error/10 hover:text-error"
          disabled={isPending}
          onClick={() => onDelete(artwork)}
        >
          <Trash2 size={14} aria-hidden />
          Eliminar
        </Button>
      </div>
    </li>
  )
}

type Tab = 'pending' | 'all'

export default function AdminArtworksPage() {
  const queryClient = useQueryClient()
  const [tab, setTab] = useState<Tab>('pending')
  const [accion, setAccion] = useState<Accion | null>(null)
  const [motivo, setMotivo] = useState(MOTIVO_POR_DEFECTO)

  const { data: pendingArtworks = [], isLoading: isLoadingPending } = useQuery(obrasPendientes)

  const { data: allArtworks = [], isLoading: isLoadingAll } = useQuery({
    queryKey: ['admin-all-artworks'],
    queryFn: () => getAllArtworks(),
    staleTime: 60 * 1000,
  })

  const refrescar = async () => {
    await queryClient.invalidateQueries({ queryKey: ['admin-pending-artworks'] })
    await queryClient.invalidateQueries({ queryKey: ['admin-all-artworks'] })
    await queryClient.invalidateQueries({ queryKey: ['admin-metrics'] })
  }

  const deleteMutation = useMutation({
    mutationFn: deleteAdminArtwork,
    onSuccess: async () => {
      await refrescar()
      toast.success('Obra eliminada.')
    },
    // 409 payment_in_progress: la obra se está pagando; el servidor explica que hay que reintentar en unas horas
    onError: (error) => toast.error(getServerDetail(error) ?? 'No se pudo eliminar la obra.'),
    onSettled: () => setAccion(null),
  })

  const moderateMutation = useMutation({
    mutationFn: ({ id, status, reason }: { id: string; status: 'DISPONIBLE' | 'INACTIVA'; reason?: string }) =>
      moderateArtwork(id, { status, reason }),
    onSuccess: async (_, { status }) => {
      toast.success(status === 'DISPONIBLE' ? 'Obra aprobada' : 'Obra rechazada; le avisamos al artista con el motivo.')
      await refrescar()
    },
    onError: () => toast.error('No se pudo procesar la acción'),
    onSettled: () => setAccion(null),
  })

  const pilotTestMutation = useMutation({
    mutationFn: (obra: Artwork) => markPilotTestArtwork(obra.id, !obra.is_pilot_test),
    onSuccess: async ({ is_pilot_test }) => {
      toast.success(is_pilot_test ? 'La obra quedó como obra de prueba del piloto.' : 'La obra ya no es de prueba del piloto.')
      await refrescar()
    },
    // 409: una orden por pagar la reserva o su subasta ya tiene pujas; el servidor dice cuál
    onError: (error) => toast.error(getServerDetail(error) ?? 'No se pudo cambiar la obra.'),
  })

  const isActionPending = moderateMutation.isPending || deleteMutation.isPending || pilotTestMutation.isPending

  const artworks: Obra[] = tab === 'pending' ? pendingArtworks : allArtworks
  const isLoading = tab === 'pending' ? isLoadingPending : isLoadingAll

  const pedirRechazo = (obra: Obra) => {
    setMotivo(MOTIVO_POR_DEFECTO)
    setAccion({ tipo: 'rechazar', obra })
  }

  const confirmar = (a: Accion) => {
    if (a.tipo === 'eliminar') deleteMutation.mutate(a.obra.id)
    else moderateMutation.mutate({ id: a.obra.id, status: 'INACTIVA', reason: motivo.trim() })
  }

  return (
    <>
      <AdminPageHeader
        title="Obras"
        subtitle={
          tab === 'pending'
            ? `${pendingArtworks.length} obra${pendingArtworks.length === 1 ? '' : 's'} pendiente${pendingArtworks.length === 1 ? '' : 's'} de revisión`
            : `${allArtworks.length} obra${allArtworks.length === 1 ? '' : 's'} en la plataforma`
        }
      />

      <ArtistasSinDatosParaVender />

      <FiltroSegmentado
        etiqueta="Lista"
        className="mb-5"
        valor={tab}
        onChange={setTab}
        opciones={[
          { valor: 'pending', etiqueta: 'Pendientes de moderación', cuenta: pendingArtworks.length },
          { valor: 'all', etiqueta: 'Todas las obras' },
        ]}
      />

      {isLoading ? (
        <div className="space-y-4">
          {Array.from({ length: 3 }).map((_, i) => (
            <div key={i} className="h-24 animate-pulse rounded-card border border-border bg-bg-card" />
          ))}
        </div>
      ) : artworks.length === 0 ? (
        <div className="flex flex-col items-center gap-3 py-24 text-text-muted">
          <CheckCircle size={40} className="opacity-30" aria-hidden />
          <p className="text-sm">
            {tab === 'pending' ? 'No hay obras pendientes de moderación.' : 'No hay obras registradas.'}
          </p>
        </div>
      ) : (
        <ul className="space-y-3">
          {artworks.map((artwork) => (
            <ArtworkRow
              key={artwork.id}
              artwork={artwork}
              onDelete={(obra) => setAccion({ tipo: 'eliminar', obra })}
              onApprove={tab === 'pending' ? (obra) => moderateMutation.mutate({ id: obra.id, status: 'DISPONIBLE' }) : undefined}
              onReject={tab === 'pending' ? pedirRechazo : undefined}
              onPilotTest={tab === 'all' ? (obra) => pilotTestMutation.mutate(obra) : undefined}
              isPending={isActionPending}
            />
          ))}
        </ul>
      )}

      <ConfirmDialog
        open={accion !== null}
        title={accion?.tipo === 'rechazar' ? 'Rechazar obra' : 'Eliminar obra'}
        description={
          accion && (
            <p>
              {accion.tipo === 'rechazar' ? (
                <>
                  La obra <strong>{accion.obra.title}</strong> no se publicará. Al artista le llega este motivo:
                </>
              ) : (
                <>
                  ¿Eliminar permanentemente <strong>{accion.obra.title}</strong>? Esta acción no se puede deshacer.
                </>
              )}
            </p>
          )
        }
        confirmLabel={isActionPending ? 'Guardando…' : accion?.tipo === 'rechazar' ? 'Rechazar' : 'Eliminar'}
        tone="danger"
        isPending={isActionPending}
        confirmDisabled={accion?.tipo === 'rechazar' && !motivo.trim()}
        onConfirm={() => confirmar(accion!)}
        onCancel={() => setAccion(null)}
      >
        {accion?.tipo === 'rechazar' && (
          <div className="space-y-1.5">
            <Label htmlFor="motivo-rechazo">Motivo del rechazo</Label>
            <Textarea
              id="motivo-rechazo"
              rows={3}
              maxLength={500}
              value={motivo}
              onChange={(e) => setMotivo(e.target.value)}
            />
          </div>
        )}
      </ConfirmDialog>
    </>
  )
}
