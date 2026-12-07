import { useQuery } from '@tanstack/react-query'

import { getMusicianWorks } from '@/api/musicians.api'
import { ObraMusicalCard } from '@/components/musician/obra-musical-card'
import { SeccionTitulo } from '@/components/profile/seccion-titulo'
import type { ArtistProfile } from '@/types/artist'

/**
 * Las obras musicales de quien también es músico, en su perfil de artista, debajo de las de arte. [slug] es el de su
 * perfil de músico. No aparece si no tiene ninguna.
 */
export function ObrasMusicalesDelArtista({ artist, slug }: { artist: ArtistProfile; slug: string }) {
  const { data: obras = [] } = useQuery({
    queryKey: ['musician-works', slug],
    queryFn: () => getMusicianWorks(slug),
  })

  if (obras.length === 0) return null
  return (
    <section className="mt-14" aria-label="Obras musicales">
      <SeccionTitulo color="var(--azul)">Obras musicales</SeccionTitulo>
      <div className="grid grid-cols-1 md:grid-cols-2 lg:grid-cols-3 gap-6">
        {obras.map((obra) => (
          <ObraMusicalCard
            key={obra.id}
            obra={{
              ...obra,
              musician_name: artist.artistic_name,
              musician_slug: slug,
              musician_image_url: artist.profile_image_url ?? '',
            }}
          />
        ))}
      </div>
    </section>
  )
}
