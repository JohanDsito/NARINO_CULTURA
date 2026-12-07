import { useQuery } from '@tanstack/react-query'

import { getArtworks } from '@/api/artworks.api'
import { ObraDeArteCard } from '@/components/artist/obra-de-arte-card'
import { SeccionTitulo } from '@/components/profile/seccion-titulo'

/**
 * Las obras de arte de quien también es artista, en su perfil de músico, debajo de las musicales. No aparece si no
 * tiene ninguna.
 */
export function ObrasDeArteDelMusico({ artistSlug, autor }: { artistSlug: string; autor: string }) {
  const { data } = useQuery({
    queryKey: ['artworks', 'artist', artistSlug],
    queryFn: () => getArtworks({ artist: artistSlug, page_size: 9 }),
  })
  const obras = data?.results ?? []

  if (obras.length === 0) return null
  return (
    <section className="mt-14" aria-label="Obras de arte">
      <SeccionTitulo color="var(--magenta)">Obras de arte</SeccionTitulo>
      <div className="grid grid-cols-1 md:grid-cols-2 lg:grid-cols-3 gap-6">
        {obras.map((artwork) => (
          <ObraDeArteCard key={artwork.id} artwork={artwork} autor={autor} />
        ))}
      </div>
    </section>
  )
}
