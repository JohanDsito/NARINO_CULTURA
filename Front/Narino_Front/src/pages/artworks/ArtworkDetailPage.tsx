import { useEffect, useState } from 'react'
import { useParams, Link, useNavigate } from 'react-router-dom'
import { useQuery, useMutation, useQueryClient } from '@tanstack/react-query'
import { ShoppingCart, Gavel, Eye, ArrowLeft, Sparkles } from 'lucide-react'
import axios from 'axios'
import { toast } from 'sonner'
import { getArtworkById, aiEnhanceArtwork } from '@/api/artworks.api'
import { addCartItem } from '@/api/marketplace.api'
import { getMyArtistProfile } from '@/api/artists.api'
import { ArtworkImage } from '@/components/artworks/artwork-image'
import { FavoriteButton } from '@/components/artworks/favorite-button'
import { ShareArtworkButton } from '@/components/artworks/share-artwork-button'
import { SugerenciaIA } from '@/components/artworks/sugerencia-ia'
import { tieneSugerencia } from '@/components/artworks/tiene-sugerencia'
import { Button } from '@/components/ui/button'
import { Badge } from '@/components/ui/badge'
import { ArtworkDetailSkeleton } from '@/components/layout/skeletons/artwork-detail-skeleton'
import { useAuthStore } from '@/store/authStore'
import { useCartStore } from '@/store/cartStore'
import { OBRA_DE_PRUEBA } from '@/constants/labels'
import { ROUTES } from '@/constants/routes'
import { formatCurrency } from '@/utils'
import { getApiErrorMessage } from '@/utils/apiError'
import { optimizeImage } from '@/utils/cloudinary'
import { rememberCategory } from '@/utils/recentCategories'
import { artworkStatus } from '@/constants/labels'
import { useEsAdmin } from '@/hooks/useEsAdmin'

export default function ArtworkDetailPage() {
  const { id } = useParams<{ id: string }>()
  const navigate = useNavigate()
  const isAuthenticated = useAuthStore((s) => s.isAuthenticated)
  // V-0035: el administrador modera la obra, no la compra
  const esAdmin = useEsAdmin()
  const isArtist = useAuthStore((s) => s.user?.role === 'artist')
  const addLocalItem = useCartStore((s) => s.addItem)
  const queryClient = useQueryClient()
  const [selectedImage, setSelectedImage] = useState(0)

  const { data: artwork, isLoading, isError } = useQuery({
    queryKey: ['artwork', id],
    queryFn: () => getArtworkById(id!),
    enabled: Boolean(id),
  })

  // RF31: la categoría consultada se recuerda en este navegador para las recomendaciones del inicio
  const viewedCategory = artwork?.category
  useEffect(() => {
    rememberCategory(viewedCategory)
  }, [viewedCategory])

  const addToServerCartMutation = useMutation({
    mutationFn: () => addCartItem(id!),
    onSuccess: () => {
      toast.success('Obra agregada al carrito')
      void queryClient.invalidateQueries({ queryKey: ['server-cart'] })
    },
    onError: (error) => toast.error(getApiErrorMessage(error)),
  })

  // Solo la dueña o el dueño de la obra puede mejorarla con IA (el backend responde 403 a cualquier otra cuenta):
  // se compara su perfil de artista con el artista de la obra.
  const { data: myArtistProfile } = useQuery({
    queryKey: ['artist-profile', 'me'],
    queryFn: () => getMyArtistProfile(),
    enabled: isAuthenticated && isArtist,
  })

  // La variable es la descripción actual: sirve para saber si la IA sugirió algo distinto
  const aiEnhanceMutation = useMutation<Awaited<ReturnType<typeof aiEnhanceArtwork>>, Error, string>({
    mutationFn: () => aiEnhanceArtwork(id!),
    // La sugerencia no reemplaza la descripción (#S2): queda para que la dueña la revise
    onSuccess: (resultado, descripcion) => {
      toast.success(
        tieneSugerencia({ ai_description: resultado.ai_description, description: descripcion })
          ? 'Te sugerimos una descripción: revísala antes de usarla.'
          : 'La IA no encontró una descripción distinta a la tuya.',
      )
      void queryClient.invalidateQueries({ queryKey: ['artwork', id] })
    },
    onError: (error) => {
      toast.error(
        axios.isAxiosError(error) && error.response?.status === 429
          ? 'Usaste la IA muchas veces seguidas. Intenta en un minuto.'
          : 'El servicio de IA no está disponible.',
      )
    },
  })

  if (isLoading) return <ArtworkDetailSkeleton label="Cargando obra…" />

  if (isError || !artwork) {
    return (
      <div className="min-h-screen pt-24 flex flex-col items-center gap-4">
        <p className="text-text-muted font-body">No se encontró esta obra.</p>
        <Link to={ROUTES.ARTWORKS} className="text-magenta hover:underline font-body text-sm">
          ← Volver al catálogo
        </Link>
      </div>
    )
  }

  const handleAddToCart = () => {
    if (isAuthenticated) {
      addToServerCartMutation.mutate()
    } else {
      const mainImage =
        artwork.main_image_url ||
        artwork.images?.[0]?.image_url ||
        ''
      addLocalItem({
        id: artwork.id,
        artwork_id: artwork.id,
        title: artwork.title,
        artist_name: artwork.artist_name ?? '',
        price: parseFloat(artwork.price),
        image: mainImage,
      })
      toast.success('Obra agregada al carrito')
    }
  }

  const images = [
    ...(artwork.main_image_url ? [artwork.main_image_url] : []),
    // copia antes de ordenar: sort() mutaría los datos en caché de React Query
    ...[...(artwork.images ?? [])].sort((a, b) => a.order - b.order).map((img) => img.image_url),
  ].filter(Boolean)

  const status = artworkStatus(artwork.status)

  return (
    <div className="min-h-screen pt-16">
      <div className="mx-auto max-w-6xl px-6 py-8">
        {/* Breadcrumb */}
        <Link
          to={ROUTES.ARTWORKS}
          className="inline-flex items-center gap-1.5 text-text-muted hover:text-magenta font-body text-sm no-underline transition-colors mb-8"
        >
          <ArrowLeft size={14} /> Catálogo
        </Link>

        <div className="grid grid-cols-1 lg:grid-cols-2 gap-12">
          {/* Galería */}
          <div className="space-y-3">
            <div className="aspect-[4/3] overflow-hidden rounded-card bg-bg-card">
              <ArtworkImage src={images[selectedImage]} alt={artwork.title} accent="magenta" iconSize={56} width={1000} priority sizes="(min-width: 1024px) 50vw, 100vw" />
            </div>
            {images.length > 1 && (
              <div className="flex gap-2 overflow-x-auto pb-1">
                {images.map((img, i) => (
                  <button
                    key={i}
                    onClick={() => setSelectedImage(i)}
                    className={`flex-none w-16 h-16 rounded-md overflow-hidden border-2 transition-colors ${
                      selectedImage === i ? 'border-magenta' : 'border-transparent'
                    }`}
                  >
                    <img src={optimizeImage(img, 160)} alt="" loading="lazy" className="w-full h-full object-cover" />
                  </button>
                ))}
              </div>
            )}
          </div>

          {/* Información */}
          <div className="space-y-6">
            <div>
              <div className="flex items-center gap-2 mb-2">
                <Badge variant={status.variant}>{status.label}</Badge>
                {artwork.is_pilot_test && <Badge variant="oro">{OBRA_DE_PRUEBA}</Badge>}
                {artwork.views_count > 0 && (
                  <span className="flex items-center gap-1 font-body text-[12px] text-text-muted">
                    <Eye size={12} /> {artwork.views_count} vistas
                  </span>
                )}
              </div>
              <h1 className="font-display font-bold text-text-primary text-[32px] leading-tight mb-2">
                {artwork.title}
              </h1>
              {artwork.artist_name && (
                <p className="font-body text-text-secondary text-[15px] mb-1">
                  de{' '}
                  {artwork.artist_slug ? (
                    <Link to={ROUTES.ARTIST_DETAIL(artwork.artist_slug)} className="font-semibold text-magenta hover:underline">
                      {artwork.artist_name}
                    </Link>
                  ) : (
                    <span className="font-semibold text-text-primary">{artwork.artist_name}</span>
                  )}
                </p>
              )}
              {artwork.category_detail && (
                <p className="font-body text-text-muted text-sm mb-1">{artwork.category_detail.name}</p>
              )}
            </div>

            {/* Precio */}
            <p className="font-display font-extrabold text-naranja text-[36px]">
              {formatCurrency(parseFloat(artwork.price))}
            </p>

            {/* Descripción */}
            {/* Descripción: en público, solo la del artista (#S2) */}
            {artwork.description && (
              <div>
                <p className="font-body text-text-primary text-[15px] leading-relaxed">{artwork.description}</p>
              </div>
            )}
            {myArtistProfile?.id === artwork.artist && <SugerenciaIA artwork={artwork} />}

            {/* Detalles técnicos */}
            <div className="grid grid-cols-2 gap-4 py-4 border-t border-border">
              {artwork.technique && (
                <div>
                  <p className="font-body text-[11px] uppercase tracking-widest text-text-muted mb-1">Técnica</p>
                  <p className="font-body text-sm text-text-primary">{artwork.technique}</p>
                </div>
              )}
              {artwork.dimensions && (
                <div>
                  <p className="font-body text-[11px] uppercase tracking-widest text-text-muted mb-1">Dimensiones</p>
                  <p className="font-body text-sm text-text-primary">{artwork.dimensions}</p>
                </div>
              )}
              {artwork.material && (
                <div>
                  <p className="font-body text-[11px] uppercase tracking-widest text-text-muted mb-1">Material</p>
                  <p className="font-body text-sm text-text-primary">{artwork.material}</p>
                </div>
              )}
            </div>

            {/* Acciones */}
            <div className="flex flex-col gap-3">
              {artwork.status === 'DISPONIBLE' && !esAdmin && (
                <Button
                  variant="primary"
                  className="gap-2 w-full"
                  onClick={handleAddToCart}
                  disabled={addToServerCartMutation.isPending}
                >
                  <ShoppingCart size={18} />
                  Agregar al carrito
                </Button>
              )}
              {artwork.status === 'EN_SUBASTA' && (
                <Button
                  variant="gold"
                  className="gap-2 w-full"
                  onClick={() => navigate(ROUTES.AUCTIONS)}
                >
                  <Gavel size={18} />
                  Ver subastas activas
                </Button>
              )}
              <FavoriteButton artworkId={artwork.id} />
              <ShareArtworkButton
                artworkId={artwork.id}
                title={artwork.title}
                artistName={artwork.artist_name}
              />
              {myArtistProfile?.id === artwork.artist && artwork.status === 'DISPONIBLE' && (
                <Button
                  variant="secondary"
                  className="gap-2 w-full"
                  onClick={() => aiEnhanceMutation.mutate(artwork.description)}
                  disabled={aiEnhanceMutation.isPending}
                >
                  <Sparkles size={16} />
                  {aiEnhanceMutation.isPending ? 'Mejorando con IA…' : 'Mejorar descripción con IA'}
                </Button>
              )}
            </div>
          </div>
        </div>
      </div>
    </div>
  )
}
