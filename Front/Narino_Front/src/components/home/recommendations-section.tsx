import { useQuery } from '@tanstack/react-query'
import { format } from 'date-fns'
import { es } from 'date-fns/locale'
import { CalendarDays, Sparkles } from 'lucide-react'
import { Link } from 'react-router-dom'

import { getRecommendations } from '@/api/recommendations.api'
import { ArtworkCard } from '@/components/artworks/artwork-card'
import { Card } from '@/components/ui/card'
import { recommendationReason } from '@/constants/labels'
import { ROUTES } from '@/constants/routes'
import { getRecentCategories } from '@/utils/recentCategories'

function Motivo({ code }: { code: string }) {
  return (
    <p className="mt-2 inline-flex items-center gap-1 font-body text-[12px] font-semibold text-magenta">
      <Sparkles size={12} aria-hidden />
      {recommendationReason(code)}
    </p>
  )
}

/**
 * RF31: obras y eventos recomendados en el inicio. Con sesión, según los artistas que la persona sigue y sus
 * categorías de interés; sin sesión, lo popular de la semana. Si la consulta falla o no hay nada, no se muestra.
 */
export function RecommendationsSection({ signedIn }: { signedIn: boolean }) {
  const categories = getRecentCategories()
  const { data } = useQuery({
    queryKey: ['recommendations', signedIn, categories.join(',')],
    queryFn: () => getRecommendations(categories),
  })
  if (!data || (data.artworks.length === 0 && data.events.length === 0)) return null

  return (
    <section className="mt-14" aria-labelledby="recomendaciones-titulo">
      <p className="nc-eyebrow text-magenta">Para descubrir</p>
      <h2 id="recomendaciones-titulo" className="text-2xl font-extrabold text-text-primary">
        {signedIn ? 'Recomendado para ti' : 'Populares esta semana'}
      </h2>
      {data.artworks.length > 0 && (
        <div className="mt-5 grid grid-cols-1 gap-5 sm:grid-cols-2 lg:grid-cols-3 xl:grid-cols-4">
          {data.artworks.map((artwork) => (
            <ArtworkCard key={artwork.id} artwork={artwork} footer={<Motivo code={artwork.recommendation_reason} />} />
          ))}
        </div>
      )}
      {data.events.length > 0 && (
        <ul className="mt-6 grid gap-3 sm:grid-cols-2 lg:grid-cols-3" aria-label="Eventos recomendados">
          {data.events.map((event) => (
            <li key={event.id}>
              <Link to={ROUTES.EVENT_DETAIL(event.id)} className="no-underline">
                <Card className="flex h-full flex-col gap-1">
                  <span className="inline-flex items-center gap-1 text-[12px] text-text-muted">
                    <CalendarDays size={12} aria-hidden />
                    {format(new Date(event.start_date), "EEEE d 'de' MMMM, HH:mm", { locale: es })}
                  </span>
                  <h3 className="font-display text-[15px] font-bold text-text-primary">{event.title}</h3>
                  <Motivo code={event.recommendation_reason} />
                </Card>
              </Link>
            </li>
          ))}
        </ul>
      )}
    </section>
  )
}
