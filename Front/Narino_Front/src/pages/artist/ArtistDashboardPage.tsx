import { useEffect } from 'react'
import { Link, useLocation } from 'react-router-dom'
import { useQuery } from '@tanstack/react-query'
import { CalendarPlus, ImagePlus, Images, Palette, Wallet } from 'lucide-react'

import {
  getArtistFollowers,
  getMyArtistProfile,
  getMyFollowing,
  uploadArtistProfileImage,
} from '@/api/artists.api'
import { ArtistProfileForm } from '@/components/artist/artist-profile-form'
import { PayoutAccountForm } from '@/components/artist/payout-account-form'
import { ShippingSettingsForm } from '@/components/artist/shipping-settings-form'
import { FollowStatsCard } from '@/components/profile/follow-stats-card'
import { ProfileImageUpload } from '@/components/profile/profile-image-upload'
import { Button } from '@/components/ui/button'
import { Skeleton } from '@/components/ui/skeleton'
import { useAuthStore } from '@/store/authStore'
import { DashboardActionCard } from '@/components/profile/dashboard-action-card'
import { ROUTES } from '@/constants/routes'
import { useProfileImageUpload } from '@/hooks/useProfileImageUpload'

export default function ArtistDashboardPage() {
  const user = useAuthStore((s) => s.user)

  const profileQuery = useQuery({
    queryKey: ['artist-profile', 'me'],
    queryFn: () => getMyArtistProfile(),
    enabled: user?.role === 'artist',
  })
  const profile = profileQuery.data ?? null
  // «Datos de pago» del menú de la cuenta (#512) llega con #datos-de-pago: se baja a la sección cuando ya está
  const { hash } = useLocation()
  useEffect(() => {
    if (hash && profile) document.getElementById(hash.slice(1))?.scrollIntoView({ block: 'start' })
  }, [hash, profile])

  const uploadImageMutation = useProfileImageUpload({
    slug: profile?.slug,
    profileQueryKey: ['artist-profile', 'me'],
    upload: uploadArtistProfileImage,
  })

  return (
    <div className="min-h-screen pt-16">
      <div className="mx-auto flex w-full max-w-6xl flex-col gap-6 px-6 py-8 md:px-10">
        <section className="flex flex-col gap-4 md:flex-row md:items-end md:justify-between">
          <div>
            <p className="text-sm font-medium text-text-secondary">Panel de artista</p>
            <h1 className="text-3xl font-semibold tracking-tight text-text-primary">
              Perfil y portafolio
            </h1>
          </div>
          <div className="flex items-center gap-3">
            {profile?.slug && (
              <Button asChild variant="outline">
                <Link to={ROUTES.ARTIST_DETAIL(profile.slug)}>Ver mi perfil público</Link>
              </Button>
            )}
            <Button asChild>
              <Link to={ROUTES.DASHBOARD.ARTWORKS_NEW} className="gap-2">
                <ImagePlus size={16} />
                Añadir obra
              </Link>
            </Button>
          </div>
        </section>

        <section className="grid gap-5 lg:grid-cols-[1.4fr_0.8fr] lg:items-start">
          {/* Left column: form + action cards */}
          <div className="flex flex-col gap-5">
            {profileQuery.isLoading ? (
              <Skeleton className="h-[420px] w-full rounded-card" />
            ) : (
              <ArtistProfileForm key={profile?.slug ?? 'nuevo'} profile={profile} user={user} />
            )}

            {/* Action cards */}
            <div className="grid gap-5 sm:grid-cols-2">
              <DashboardActionCard icon={Palette} title="Obras" description="Administra tus obras publicadas, crea una nueva pieza o edita las existentes.">
                <div className="grid gap-2">
                  <Button asChild variant="outline">
                    <Link to={ROUTES.DASHBOARD.ARTWORKS}>Ver mis obras</Link>
                  </Button>
                  <Button asChild>
                    <Link to={ROUTES.DASHBOARD.ARTWORKS_NEW}>Añadir obra</Link>
                  </Button>
                </div>
              </DashboardActionCard>

              <DashboardActionCard icon={Images} title="Fotos y videos" description="Sube imágenes y videos de tu proceso, tus exposiciones o tus presentaciones, con su título y descripción.">
                <Button asChild variant="outline" className="w-full">
                  <Link to={ROUTES.DASHBOARD.PORTFOLIO}>Gestionar fotos y videos</Link>
                </Button>
              </DashboardActionCard>

              <DashboardActionCard icon={Wallet} title="Mis pagos" description="Lo que te corresponde de tus ventas y cuándo te lo transferimos.">
                <Button asChild variant="outline" className="w-full">
                  <Link to={ROUTES.DASHBOARD.PAYOUTS}>Ver mis pagos</Link>
                </Button>
              </DashboardActionCard>

              <DashboardActionCard icon={CalendarPlus} title="Eventos" description="Publica exposiciones, talleres o presentaciones. Será revisado por el administrador antes de aparecer en el calendario.">
                <Button asChild className="w-full">
                  <Link to={ROUTES.DASHBOARD.EVENTS_NEW}>Crear evento</Link>
                </Button>
              </DashboardActionCard>
            </div>

            {profile && (
              <div id="datos-de-pago" className="scroll-mt-20">
                <PayoutAccountForm />
              </div>
            )}
            {profile && (
              <div id="envios" className="scroll-mt-20">
                <ShippingSettingsForm />
              </div>
            )}
          </div>

          {/* Right column */}
          <div className="flex flex-col gap-5">
            <ProfileImageUpload
              currentUrl={profile?.profile_image_url || undefined}
              name={profile?.artistic_name || (user?.first_name ?? '?')}
              onUpload={(file) => uploadImageMutation.mutateAsync(file)}
              isPending={uploadImageMutation.isPending}
              disabled={!profile?.slug}
            />

            <FollowStatsCard
              followersCount={profile?.followers_count ?? 0}
              followersQueryKey={['artist-followers', profile?.slug]}
              fetchFollowers={() => getArtistFollowers(profile!.slug)}
              followingQueryKey={['artist-following', user?.id]}
              fetchFollowing={() => getMyFollowing()}
              enabled={Boolean(profile?.slug)}
            />
          </div>
        </section>
      </div>
    </div>
  )
}
