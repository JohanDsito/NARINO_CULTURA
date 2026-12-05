import { useMutation, useQuery, useQueryClient } from '@tanstack/react-query'
import { Link, useNavigate, useParams } from 'react-router-dom'
import { toast } from 'sonner'

import { getMyArtistProfile } from '@/api/artists.api'
import { getArtworks } from '@/api/artworks.api'
import { createAuction, getAuctionById, updateAuction } from '@/api/auctions.api'
import { AuctionForm } from '@/components/auctions/auction-form'
import { FormSkeleton } from '@/components/layout/skeletons/form-skeleton'
import { PageShell } from '@/components/layout/page-shell'
import { ROUTES } from '@/constants/routes'
import { useAuthStore } from '@/store/authStore'
import { buildCreatePayload, buildUpdatePayload, type AuctionFormValues } from '@/utils/auctionSchedule'
import { getApiErrorMessage } from '@/utils/apiError'
import { missingSaleData } from '@/api/shipping.api'
import { FaltanDatosParaVender } from '@/components/artist/faltan-datos-para-vender'

/** Mensaje y enlace cuando el formulario no se puede mostrar. */
function Notice({ text, to, label }: { text: string; to: string; label: string }) {
  return (
    <div className="rounded-card border border-border bg-bg-card p-6 text-center space-y-3">
      <p className="font-body text-sm text-text-muted">{text}</p>
      <Link to={to} className="font-body text-sm font-semibold text-oro hover:underline">
        {label}
      </Link>
    </div>
  )
}

/** Abrir una subasta (`/auctions/new`) o editar una en revisión (`/auctions/:id/edit`). */
export default function AuctionFormPage() {
  const { id } = useParams<{ id: string }>()
  const editing = Boolean(id)
  const navigate = useNavigate()
  const queryClient = useQueryClient()
  const userId = useAuthStore((s) => s.user?.id)

  const auctionQuery = useQuery({
    queryKey: ['auction', id],
    queryFn: () => getAuctionById(id!),
    enabled: editing,
  })
  const profileQuery = useQuery({
    queryKey: ['artist-profile', 'me'],
    queryFn: () => getMyArtistProfile(),
    enabled: !editing,
  })
  const slug = profileQuery.data?.slug
  const artworksQuery = useQuery({
    queryKey: ['artist-artworks', slug, 'auction'],
    // Solo las DISPONIBLES (las únicas que se pueden subastar); 100 es el máximo por página del backend
    queryFn: () => getArtworks({ artist: slug!, status: 'DISPONIBLE', page_size: 100 }),
    enabled: Boolean(slug),
  })

  const mutation = useMutation({
    mutationFn: ({ values, artwork }: { values: AuctionFormValues; artwork: string }) => {
      if (editing) return updateAuction(id!, buildUpdatePayload(auctionQuery.data!, values))
      return createAuction(buildCreatePayload(artwork, { ...values, days: values.days! }))
    },
    onSuccess: (saved) => {
      queryClient.invalidateQueries({ queryKey: ['auctions'] })
      queryClient.invalidateQueries({ queryKey: ['auction-history'] })
      queryClient.invalidateQueries({ queryKey: ['auction', saved.id] })
      toast.success(
        editing
          ? 'Guardamos los cambios de tu subasta.'
          : 'Subasta enviada. Saldrá en vivo cuando un administrador la apruebe.',
      )
      navigate(ROUTES.AUCTION_DETAIL(saved.id))
    },
  })

  const title = editing ? 'Editar subasta' : 'Abrir subasta'
  const loading = editing ? auctionQuery.isLoading : profileQuery.isLoading || artworksQuery.isLoading
  if (loading) return <FormSkeleton label="Cargando…" campos={5} />

  let content
  if (editing) {
    const auction = auctionQuery.data
    if (auctionQuery.isError || !auction) {
      content = <Notice text="No se encontró esta subasta." to={ROUTES.AUCTIONS} label="← Volver a subastas" />
    } else if (auction.seller !== userId || auction.status !== 'PENDIENTE') {
      content = (
        <Notice
          text="Solo puedes editar tus subastas mientras están en revisión."
          to={ROUTES.AUCTION_DETAIL(auction.id)}
          label="Ver la subasta"
        />
      )
    } else {
      content = (
        <AuctionForm
          auction={auction}
          isPending={mutation.isPending}
          serverError={mutation.isError ? getApiErrorMessage(mutation.error) : null}
          onSubmit={(values, artwork) => {
            if (Object.keys(buildUpdatePayload(auction, values)).length === 0) {
              toast.info('No cambiaste nada.')
              return
            }
            mutation.mutate({ values, artwork })
          }}
        />
      )
    }
  } else if (profileQuery.isError || artworksQuery.isError) {
    content = <Notice text="No pudimos cargar tus obras." to={ROUTES.AUCTIONS} label="← Volver a subastas" />
  } else if (!profileQuery.data) {
    content = (
      <Notice
        text="Para abrir una subasta primero crea tu perfil de artista."
        to={ROUTES.DASHBOARD.SELECT}
        label="Crear mi perfil"
      />
    )
  } else {
    const available = (artworksQuery.data?.results ?? []).filter((a) => a.status === 'DISPONIBLE')
    content =
      available.length === 0 ? (
        <Notice
          text='No tienes obras disponibles para subastar. Publica una primero desde "Mis obras".'
          to={ROUTES.DASHBOARD.ARTWORKS_NEW}
          label="Publicar una obra"
        />
      ) : (
        <div className="space-y-4">
          <FaltanDatosParaVender error={mutation.error} />
          <AuctionForm
            artworks={available}
            isPending={mutation.isPending}
            serverError={mutation.isError && !missingSaleData(mutation.error) ? getApiErrorMessage(mutation.error) : null}
            onSubmit={(values, artwork) => mutation.mutate({ values, artwork })}
          />
        </div>
      )
  }

  return (
    <div className="min-h-screen">
      <PageShell eyebrow="Subastas" accent="oro" title={title} className="max-w-2xl">
        <div className="mt-6">{content}</div>
      </PageShell>
    </div>
  )
}
