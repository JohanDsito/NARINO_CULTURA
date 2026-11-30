import { useState } from 'react'
import { Link } from 'react-router-dom'
import { useMutation, useQuery, useQueryClient } from '@tanstack/react-query'
import { ArrowLeft, Images } from 'lucide-react'
import { toast } from 'sonner'

import {
  deletePortfolioItem,
  listMyPortfolio,
  reorderPortfolio,
  updatePortfolioItem,
  uploadPortfolioItem,
  type PortfolioItem,
  type PortfolioItemPayload,
} from '@/api/portfolio.api'
import { MediaGridSkeleton } from '@/components/layout/skeletons/media-grid-skeleton'
import { PortfolioItemCard } from '@/components/portfolio/portfolio-item-card'
import { PortfolioUploadForm } from '@/components/portfolio/portfolio-upload-form'
import { ConfirmDialog } from '@/components/ui/confirm-dialog'
import { ROUTES } from '@/constants/routes'
import { getApiErrorMessage } from '@/utils/apiError'

const KEY = ['portfolio', 'me']

/** «Fotos y videos» del panel del artista (#70): subir, editar, ordenar y borrar. */
export default function ArtistPortfolioPage() {
  const queryClient = useQueryClient()
  const [toDelete, setToDelete] = useState<PortfolioItem | null>(null)

  const { data: items = [], isLoading, isError } = useQuery({ queryKey: KEY, queryFn: () => listMyPortfolio() })

  const refresh = () => queryClient.invalidateQueries({ queryKey: KEY })
  const fail = (error: unknown) => toast.error(getApiErrorMessage(error))

  const upload = useMutation({
    mutationFn: (payload: PortfolioItemPayload & { file: File }) => uploadPortfolioItem(payload),
    onSuccess: (item) => {
      toast.success(`Agregamos «${item.title}» a tus fotos y videos.`)
      void refresh()
    },
    onError: fail,
  })
  const update = useMutation({
    mutationFn: ({ id, changes }: { id: string; changes: PortfolioItemPayload }) => updatePortfolioItem(id, changes),
    onSuccess: () => {
      toast.success('Guardamos los cambios.')
      void refresh()
    },
    onError: fail,
  })
  const reorder = useMutation({
    mutationFn: (ids: string[]) => reorderPortfolio(ids),
    onSuccess: (ordered) => queryClient.setQueryData(KEY, ordered),
    onError: (error) => {
      fail(error)
      void refresh()
    },
  })
  const remove = useMutation({
    mutationFn: (item: PortfolioItem) => deletePortfolioItem(item.id),
    onSuccess: (_, item) => {
      toast.success(`Borramos «${item.title}».`)
      setToDelete(null)
      void refresh()
    },
    onError: (error) => {
      setToDelete(null)
      fail(error)
    },
  })

  const busy = update.isPending || reorder.isPending || remove.isPending

  const move = (index: number, direction: -1 | 1) => {
    const ids = items.map((item) => item.id)
    ;[ids[index], ids[index + direction]] = [ids[index + direction], ids[index]]
    reorder.mutate(ids)
  }

  return (
    <div className="min-h-screen pt-16">
      <main className="mx-auto flex w-full max-w-6xl flex-col gap-6 px-6 py-8 md:px-10">
        <Link to={ROUTES.DASHBOARD.PROFILE} className="flex items-center gap-1.5 text-sm text-text-muted no-underline">
          <ArrowLeft size={14} aria-hidden /> Volver al panel
        </Link>
        <div>
          <p className="text-sm font-medium text-text-secondary">Panel de artista</p>
          <h1 className="text-3xl font-semibold tracking-tight text-text-primary">Fotos y videos</h1>
          <p className="mt-1 text-sm text-text-muted">
            Muestra tu proceso, tus exposiciones o tus presentaciones. Aparecen en tu perfil público, en este orden.
          </p>
        </div>

        <PortfolioUploadForm
          isPending={upload.isPending}
          onSubmit={(payload) => upload.mutateAsync(payload).then(() => true, () => false)}
        />

        {isLoading ? (
          <MediaGridSkeleton label="Cargando tus fotos y videos…" />
        ) : isError ? (
          <p className="text-sm text-error">No pudimos cargar tus fotos y videos. Recarga la página.</p>
        ) : items.length === 0 ? (
          <div className="flex flex-col items-center gap-3 py-12 text-center">
            <Images size={32} className="text-text-muted" aria-hidden />
            <p className="font-body text-sm text-text-muted">Todavía no has subido fotos ni videos.</p>
          </div>
        ) : (
          <div className="grid grid-cols-1 gap-6 md:grid-cols-2 lg:grid-cols-3">
            {items.map((item, index) => (
              <PortfolioItemCard
                key={item.id}
                item={item}
                isFirst={index === 0}
                isLast={index === items.length - 1}
                busy={busy}
                onSave={(changes) => update.mutateAsync({ id: item.id, changes }).then(() => true, () => false)}
                onMove={(direction) => move(index, direction)}
                onDelete={() => setToDelete(item)}
              />
            ))}
          </div>
        )}
      </main>

      <ConfirmDialog
        open={toDelete !== null}
        title="¿Borrar este elemento?"
        description={toDelete ? `«${toDelete.title}» dejará de aparecer en tu perfil. No se puede deshacer.` : undefined}
        confirmLabel="Sí, borrar"
        cancelLabel="Mantenerlo"
        tone="danger"
        isPending={remove.isPending}
        onConfirm={() => remove.mutate(toDelete!)}
        onCancel={() => setToDelete(null)}
      />
    </div>
  )
}
