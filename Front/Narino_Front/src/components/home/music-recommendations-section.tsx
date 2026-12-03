import { useQuery } from '@tanstack/react-query'

import { getRecommendations } from '@/api/recommendations.api'
import { MusicaRecomendadaCard } from '@/components/home/musica-recomendada-card'
import { getRecentCategories } from '@/utils/recentCategories'

/**
 * «Música recomendada para ti» en el inicio (V-0033), al mismo nivel que las obras recomendadas. Usa la misma consulta
 * de recomendaciones (RF31), así que no hace otra petición. Si no hay música o la consulta falla, no se muestra.
 */
export function MusicRecommendationsSection({ signedIn }: { signedIn: boolean }) {
  const categories = getRecentCategories()
  const { data } = useQuery({
    queryKey: ['recommendations', signedIn, categories.join(',')],
    queryFn: () => getRecommendations(categories),
  })
  if (!data || data.music.length === 0) return null

  return (
    <section className="mt-14" aria-labelledby="musica-recomendada-titulo">
      <p className="nc-eyebrow text-azul">Música de Nariño</p>
      <h2 id="musica-recomendada-titulo" className="text-2xl font-extrabold text-text-primary">
        {signedIn ? 'Música recomendada para ti' : 'Música nueva y lo más seguido'}
      </h2>
      <ul className="mt-5 grid grid-cols-1 gap-5 sm:grid-cols-2 lg:grid-cols-3 xl:grid-cols-4" aria-label="Temas recomendados">
        {data.music.map((tema) => (
          <li key={tema.id}>
            <MusicaRecomendadaCard tema={tema} signedIn={signedIn} />
          </li>
        ))}
      </ul>
    </section>
  )
}
