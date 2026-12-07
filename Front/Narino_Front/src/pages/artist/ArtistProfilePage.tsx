import { useParams, Link } from 'react-router-dom'
import { useQuery, useMutation, useQueryClient } from '@tanstack/react-query'
import { UserPlus, UserCheck, ArrowLeft, Palette, BadgeCheck } from 'lucide-react'
import { toast } from 'sonner'
import { getArtistBySlug, followArtist } from '@/api/artists.api'
import { getArtworks } from '@/api/artworks.api'
import { getArtistPortfolio } from '@/api/portfolio.api'
import { PortfolioGallery } from '@/components/portfolio/portfolio-gallery'
import { ObraDeArteCard } from '@/components/artist/obra-de-arte-card'
import { ObrasMusicalesDelArtista } from '@/components/musician/obras-musicales-del-artista'
import { SeccionTitulo } from '@/components/profile/seccion-titulo'
import { Button } from '@/components/ui/button'
import { Badge } from '@/components/ui/badge'
import { ProfileSkeleton } from '@/components/layout/skeletons/profile-skeleton'
import { useAuthStore } from '@/store/authStore'
import { ENDORSEMENT_LABEL, profileType } from '@/constants/labels'
import { ROLE } from '@/constants/roles'
import { ArtistServices, WorkshopMembersList } from '@/components/artist/artist-public-details'
import { enlacesDeContacto } from '@/components/profile/enlaces-de-contacto'
import { TelefonoPublico } from '@/components/profile/telefono-publico'
import { EndorsementToggle } from '@/components/artist/endorsement-toggle'
import { ROUTES } from '@/constants/routes'
import { ProfileStat, SocialLinks } from '@/components/profile/public-profile'
import { conSeguimiento, refrescarSeguimientos } from '@/utils/seguimientos'
import type { ArtistProfile } from '@/types/artist'
import { FotoAmpliable } from '@/components/ui/foto-ampliable'
import { useEsAdmin } from '@/hooks/useEsAdmin'

export default function ArtistProfilePage() {
  const { slug } = useParams<{ slug: string }>()
  const isAuthenticated = useAuthStore((s) => s.isAuthenticated)
  // V-0035: el administrador no sigue a nadie
  const esAdmin = useEsAdmin()
  const isAdmin = useAuthStore((s) => s.user?.role === ROLE.admin)
  const queryClient = useQueryClient()

  const { data: artist, isLoading, isError } = useQuery({
    queryKey: ['artist', slug],
    queryFn: () => getArtistBySlug(slug!),
    enabled: Boolean(slug),
  })

  const isFollowing = artist?.is_following ?? false

  const { data: artworksData } = useQuery({
    queryKey: ['artworks', 'artist', slug],
    queryFn: () => getArtworks({ artist: slug, page_size: 9 }),
    enabled: Boolean(slug),
  })

  const { data: portfolio = [] } = useQuery({
    queryKey: ['portfolio', 'artist', slug],
    queryFn: () => getArtistPortfolio(slug!),
    enabled: Boolean(slug),
  })

  const followMutation = useMutation({
    // El slug viaja con la petición: si se cambia de artista mientras responde, el resultado se guarda en el correcto
    mutationFn: (target: string) => followArtist(target),
    onSuccess: (res, target) => {
      queryClient.setQueryData<ArtistProfile>(['artist', target], (old) => old && conSeguimiento(old, res.following))
      toast.success(res.detail)
      // También su perfil de músico, los directorios y las listas de seguidos (V-0032)
      refrescarSeguimientos(queryClient)
    },
    onError: () => toast.error('No se pudo actualizar el seguimiento.'),
  })

  if (isLoading) return <ProfileSkeleton label="Cargando perfil…" />

  if (isError || !artist) {
    return (
      <div className="min-h-screen pt-24 flex flex-col items-center gap-4">
        <p className="text-text-muted font-body">No se encontró este perfil de artista.</p>
        <Link to={ROUTES.ARTISTS} className="text-magenta hover:underline font-body text-sm">
          ← Volver al directorio
        </Link>
      </div>
    )
  }

  const artworks = artworksData?.results ?? []
  const artworksCount = artworksData?.count ?? 0

  // V-0035: el contacto sale de la cuenta, y solo si la persona lo publicó
  const socialLinks = enlacesDeContacto(artist.contact, 'hover:text-magenta')

  return (
    <div className="min-h-screen pt-16">
      {/* Breadcrumb integrado en el fondo oscuro */}
      <div className="px-6 md:px-16 pt-6">
        <Link
          to={ROUTES.ARTISTS}
          className="inline-flex items-center gap-1.5 text-text-secondary hover:text-text-primary font-body text-sm no-underline transition-colors pb-4"
        >
          <ArrowLeft size={14} /> Artistas
        </Link>
      </div>

      {/* Hero */}
      <section
        className="relative overflow-hidden px-6 md:px-16 pb-14 pt-8"
      >
        {/* Decoraciones */}

        <div className="max-w-5xl mx-auto flex flex-col md:flex-row gap-10 items-start relative z-10">
          {/* Avatar */}
          <div className="flex-none">
            <div className="w-28 h-28 md:w-36 md:h-36 rounded-full ring-2 ring-magenta/40 overflow-hidden bg-magenta-tint flex items-center justify-center shadow-xl">
              {artist.profile_image_url ? (
                // Tocarla la abre en grande (V-0034)
                <FotoAmpliable src={artist.profile_image_url} nombre={artist.artistic_name} className="block h-full w-full">
                  <img src={artist.profile_image_url} alt={artist.artistic_name} className="w-full h-full object-cover" />
                </FotoAmpliable>
              ) : (
                <span className="font-display font-bold text-magenta text-5xl">
                  {artist.artistic_name.charAt(0)}
                </span>
              )}
            </div>
          </div>

          {/* Info */}
          <div className="flex-1 min-w-0">
            {/* Badge */}
            <div className="flex flex-wrap gap-2 mb-3">
              {artist.is_public && <Badge variant="magenta">Perfil público</Badge>}
              {artist.profile_type === 'TALLER' && <Badge variant="azul">{profileType(artist.profile_type)}</Badge>}
              {artist.is_endorsed && (
                <Badge variant="oro" className="gap-1">
                  <BadgeCheck size={13} /> {ENDORSEMENT_LABEL}
                </Badge>
              )}
            </div>

            {/* Nombre */}
            <h1
              className="font-display font-extrabold text-text-primary leading-tight mb-1"
              style={{ fontSize: 'clamp(28px, 5vw, 44px)' }}
            >
              {artist.artistic_name}
            </h1>

            {/* Disciplina */}
            {artist.discipline && (
              <p className="font-semibold text-magenta text-[20px] mb-4">
                {artist.discipline}
              </p>
            )}

            {/* Ciudad */}
            {artist.city && (
              <p className="font-body text-text-muted text-sm mb-4">📍 {artist.city}</p>
            )}

            {/* Biografía */}
            {artist.bio && (
              <p
                className="font-body text-[14px] leading-[1.7] mb-3 max-w-2xl text-text-secondary"
              >
                {artist.bio}
              </p>
            )}

            {/* Trayectoria */}
            {artist.trajectory && (
              <p
                className="font-body text-[14px] leading-[1.7] mb-6 max-w-2xl text-text-secondary"
              >
                {artist.trajectory}
              </p>
            )}

            {/* Oficios y servicios (RF42) y contacto profesional (RF44) */}
            <ArtistServices services={artist.services ?? []} />
            <TelefonoPublico contacto={artist.contact} hover="hover:text-magenta" />

            {/* Redes sociales */}
            <SocialLinks links={socialLinks} />

            {/* Botón seguir */}
            {isAuthenticated && !esAdmin && (
              <Button
                variant={isFollowing ? 'secondary' : 'primary'}
                onClick={() => followMutation.mutate(slug!)}
                disabled={followMutation.isPending}
                className="gap-2"
              >
                {isFollowing
                  ? <><UserCheck size={16} /> Siguiendo</>
                  : <><UserPlus size={16} /> Seguir artista</>}
              </Button>
            )}

            {/* RF43: solo el administrador marca el respaldo */}
            {isAdmin && (
              <div className="mt-3">
                <EndorsementToggle slug={artist.slug} endorsed={artist.is_endorsed} />
              </div>
            )}
          </div>

          {/* Stats */}
          <div className="flex md:flex-col gap-6 md:gap-4 md:text-right text-center flex-none">
            <ProfileStat value={artist.followers_count} label="Seguidores" colorClass="text-magenta" />
            {artworksCount > 0 && <ProfileStat value={artworksCount} label="Obras" colorClass="text-magenta" />}
          </div>
        </div>
      </section>

      {/* Serpentina */}
      <div className="nc-serpentina h-[3px] w-full" aria-hidden />

      {/* Contenido */}
      <div className="max-w-5xl mx-auto px-6 md:px-16 py-12">
        <WorkshopMembersList members={artist.members ?? []} />
        {artworks.length === 0 ? (
          /* Quien también hace música no ve este aviso: sus obras musicales van debajo */
          !artist.musician_slug && (
            <div className="flex flex-col items-center gap-5 py-16 text-center">
              <div
                className="w-20 h-20 rounded-full flex items-center justify-center"
                style={{ background: 'rgba(201,146,26,0.08)' }}
              >
                <Palette size={32} style={{ color: 'rgba(201,146,26,0.4)' }} />
              </div>
              <div className="space-y-1.5">
                <p className="font-display font-semibold text-text-primary text-lg">
                  Aún no hay obras publicadas
                </p>
                <p className="font-body text-text-muted text-sm max-w-sm">
                  Cuando este artista suba su portafolio, las obras aparecerán aquí.
                </p>
              </div>
              <Link
                to={ROUTES.ARTISTS}
                className="font-body text-sm text-magenta hover:underline no-underline"
              >
                ← Explorar más artistas
              </Link>
            </div>
          )
        ) : (
          <>
            <SeccionTitulo color="var(--magenta)">{artist.musician_slug ? 'Obras de arte' : 'Portafolio'}</SeccionTitulo>
            <div className="grid grid-cols-1 md:grid-cols-2 lg:grid-cols-3 gap-6">
              {artworks.map((artwork) => (
                <ObraDeArteCard key={artwork.id} artwork={artwork} autor={artist.artistic_name} />
              ))}
            </div>
          </>
        )}

        {artist.musician_slug && <ObrasMusicalesDelArtista artist={artist} slug={artist.musician_slug} />}

        {portfolio.length > 0 && <PortfolioGallery items={portfolio} />}
      </div>
    </div>
  )
}
