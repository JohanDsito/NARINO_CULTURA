import { Link } from 'react-router-dom'
import { useQuery } from '@tanstack/react-query'
import { CalendarPlus, Music } from 'lucide-react'

import {
  getMusicianFollowers,
  getMyMusicianFollowing,
  getMyMusicianProfile,
  uploadMusicianProfileImage,
} from '@/api/musicians.api'
import { MusicianProfileForm } from '@/components/musician/musician-profile-form'
import { FollowStatsCard } from '@/components/profile/follow-stats-card'
import { ProfileImageUpload } from '@/components/profile/profile-image-upload'
import { Button } from '@/components/ui/button'
import { Skeleton } from '@/components/ui/skeleton'
import { ROUTES } from '@/constants/routes'
import { useAuthStore } from '@/store/authStore'
import { DashboardActionCard } from '@/components/profile/dashboard-action-card'
import { useProfileImageUpload } from '@/hooks/useProfileImageUpload'

export default function MusicianDashboardPage() {
  const user = useAuthStore((s) => s.user)

  const profileQuery = useQuery({
    queryKey: ['musician-profile', 'me'],
    queryFn: () => getMyMusicianProfile(),
  })

  const profile = profileQuery.data ?? null

  const uploadImageMutation = useProfileImageUpload({
    slug: profile?.slug,
    profileQueryKey: ['musician-profile', 'me'],
    upload: uploadMusicianProfileImage,
  })

  return (
    <div className="min-h-screen pt-16">
      <div className="mx-auto flex w-full max-w-6xl flex-col gap-6 px-6 py-8 md:px-10">
        <section className="flex flex-col gap-4 md:flex-row md:items-end md:justify-between">
          <div>
            <p className="text-sm font-medium text-text-secondary">Panel del músico</p>
            <h1 className="text-3xl font-semibold tracking-tight text-text-primary">
              Perfil musical
            </h1>
          </div>
          <div className="flex items-center gap-3">
            <Button asChild variant="outline">
              <Link to={ROUTES.DASHBOARD.SELECT}>← Cambiar disciplina</Link>
            </Button>
            {profile?.slug && (
              <Button asChild variant="outline">
                <Link to={ROUTES.MUSICIAN_DETAIL(profile.slug)}>Ver mi perfil público</Link>
              </Button>
            )}
            <Button asChild>
              <Link to={ROUTES.DASHBOARD.MUSICIAN.WORKS_NEW} className="gap-2">
                <Music size={16} />
                Añadir obra musical
              </Link>
            </Button>
          </div>
        </section>

        <section className="grid gap-5 lg:grid-cols-[1.4fr_0.8fr]">
          {/* Left column: form + action cards */}
          <div className="flex flex-col gap-5">
          {profileQuery.isLoading ? (
            <Skeleton className="h-[560px] w-full rounded-card" />
          ) : (
            <MusicianProfileForm key={profile?.slug ?? 'nuevo'} profile={profile} user={user} />
          )}

          {/* Action cards below the form */}
          <div className="grid gap-5 sm:grid-cols-2">
            <DashboardActionCard icon={Music} title="Obras musicales" description="Administra tus obras publicadas, añade canciones, videos o podcasts.">
              <div className="grid gap-2">
                <Button asChild variant="outline">
                  <Link to={ROUTES.DASHBOARD.MUSICIAN.WORKS}>Ver mis obras</Link>
                </Button>
                <Button asChild>
                  <Link to={ROUTES.DASHBOARD.MUSICIAN.WORKS_NEW}>Añadir obra</Link>
                </Button>
              </div>
            </DashboardActionCard>

            <DashboardActionCard icon={CalendarPlus} title="Eventos" description="Publica conciertos o presentaciones. Será revisado por el administrador antes de aparecer en el calendario.">
              <Button asChild className="w-full">
                <Link to={ROUTES.DASHBOARD.EVENTS_NEW}>Crear evento</Link>
              </Button>
            </DashboardActionCard>
          </div>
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
              followersQueryKey={['musician-followers', profile?.slug]}
              fetchFollowers={() => getMusicianFollowers(profile!.slug)}
              followingQueryKey={['musician-following', user?.id]}
              fetchFollowing={() => getMyMusicianFollowing()}
              enabled={Boolean(profile?.slug)}
            />
          </div>
        </section>
      </div>
    </div>
  )
}
