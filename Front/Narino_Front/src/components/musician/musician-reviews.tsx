import { useState } from 'react'
import type { FormEvent } from 'react'
import { useMutation, useQuery, useQueryClient } from '@tanstack/react-query'
import { Star } from 'lucide-react'
import { format } from 'date-fns'
import { es } from 'date-fns/locale'
import { toast } from 'sonner'

import { addMusicianReview, getMusicianReviews } from '@/api/musicians.api'
import { Button } from '@/components/ui/button'
import { Label } from '@/components/ui/label'
import { Textarea } from '@/components/ui/textarea'
import { LARGO } from '@/constants/limites'
import { useAuthStore } from '@/store/authStore'
import { cn } from '@/utils'
import { getApiErrorMessage } from '@/utils/apiError'

/** "1 reseña" o "N reseñas", como en la app. */
function reviewsLabel(count: number): string {
  return count === 1 ? '1 reseña' : `${count} reseñas`
}

function Stars({ value }: { value: number }) {
  return (
    <span className="inline-flex" role="img" aria-label={`${value} de 5 estrellas`}>
      {[1, 2, 3, 4, 5].map((i) => (
        <Star key={i} size={14} aria-hidden className={i <= value ? 'fill-oro-fill text-oro-fill' : 'text-border'} />
      ))}
    </span>
  )
}

/** Formulario de reseña: de 1 a 5 estrellas y un comentario opcional. */
function ReviewForm({ slug, musicianName, onDone }: { slug: string; musicianName: string; onDone: () => void }) {
  const queryClient = useQueryClient()
  const [rating, setRating] = useState(0)
  const [comment, setComment] = useState('')
  const [error, setError] = useState<string | null>(null)

  const mutation = useMutation({
    mutationFn: () => addMusicianReview(slug, { rating, comment: comment.trim() }),
    onSuccess: () => {
      queryClient.invalidateQueries({ queryKey: ['musician-reviews', slug] })
      // El promedio y el total del perfil cambian con la reseña nueva
      queryClient.invalidateQueries({ queryKey: ['musician', slug] })
      toast.success('¡Gracias por tu reseña!')
      onDone()
    },
    onError: (e) => setError(getApiErrorMessage(e)),
  })

  function handleSubmit(e: FormEvent) {
    e.preventDefault()
    if (rating < 1) return setError('Elige de 1 a 5 estrellas.')
    setError(null)
    mutation.mutate()
  }

  return (
    <form onSubmit={handleSubmit} noValidate className="space-y-4 rounded-card border border-border bg-bg-card p-5">
      <p className="font-body font-semibold text-text-primary">Reseña para {musicianName}</p>
      <div role="group" aria-label="Calificación" className="flex gap-1">
        {[1, 2, 3, 4, 5].map((i) => (
          <button
            key={i}
            type="button"
            aria-pressed={rating === i}
            aria-label={i === 1 ? '1 estrella' : `${i} estrellas`}
            onClick={() => setRating(i)}
            className="rounded p-1 transition-transform hover:scale-110"
          >
            <Star size={24} aria-hidden className={i <= rating ? 'fill-oro-fill text-oro-fill' : 'text-text-muted'} />
          </button>
        ))}
      </div>
      <div className="space-y-1.5">
        <Label htmlFor="review-comment">Cuéntanos tu experiencia (opcional)</Label>
        <Textarea id="review-comment" rows={3} maxLength={LARGO.resena} value={comment} onChange={(e) => setComment(e.target.value)} />
      </div>
      {error && (
        <p role="alert" className="font-body text-sm text-error">
          {error}
        </p>
      )}
      <div className="flex gap-3">
        <Button type="submit" variant="primary" disabled={mutation.isPending}>
          Publicar reseña
        </Button>
        <Button type="button" variant="ghost" onClick={onDone}>
          Cancelar
        </Button>
      </div>
    </form>
  )
}

/** Reseñas del perfil de un músico: resumen, lista y formulario para dejar la propia. */
export function MusicianReviews({
  slug,
  musicianName,
  average,
}: {
  slug: string
  musicianName: string
  /** Promedio que calcula el backend (average_rating). */
  average?: number | null
}) {
  const isAuthenticated = useAuthStore((s) => s.isAuthenticated)
  const [writing, setWriting] = useState(false)
  const { data: reviews = [], isLoading, isError, refetch } = useQuery({
    queryKey: ['musician-reviews', slug],
    queryFn: () => getMusicianReviews(slug),
  })

  const alreadyReviewed = reviews.some((r) => r.is_mine)

  return (
    <section aria-labelledby="musician-reviews-title" className="space-y-5">
      <div className="flex flex-wrap items-center gap-4">
        <h2 id="musician-reviews-title" className="font-display font-bold text-text-primary text-[22px]">
          Reseñas
        </h2>
        {!isLoading && !isError && (
          <p className="font-body text-sm text-text-muted">
            {reviews.length === 0 ? (
              'Sin reseñas todavía'
            ) : (
              <>
                {average ? `★ ${average.toFixed(1).replace('.', ',')} · ` : ''}
                {reviewsLabel(reviews.length)}
              </>
            )}
          </p>
        )}
        {isAuthenticated && !alreadyReviewed && !writing && !isLoading && !isError && (
          <Button variant="outline" size="sm" className="ml-auto" onClick={() => setWriting(true)}>
            Escribir una reseña
          </Button>
        )}
      </div>

      {writing && <ReviewForm slug={slug} musicianName={musicianName} onDone={() => setWriting(false)} />}

      {isLoading ? (
        <p className="font-body text-sm text-text-muted">Cargando reseñas…</p>
      ) : isError ? (
        <div className="flex flex-wrap items-center gap-3">
          <p className="font-body text-sm text-text-muted">No pudimos cargar las reseñas</p>
          <Button variant="ghost" size="sm" onClick={() => refetch()}>
            Reintentar
          </Button>
        </div>
      ) : (
        <ul className="space-y-3">
          {reviews.map((r) => (
            <li key={r.id} className={cn('rounded-card border border-border bg-bg-card p-4', r.is_mine && 'border-oro')}>
              <div className="flex flex-wrap items-center gap-2">
                <Stars value={r.rating} />
                <span className="font-body text-sm font-semibold text-text-primary">
                  {r.is_mine ? `${r.reviewer_name} (tú)` : r.reviewer_name}
                </span>
                <span className="font-body text-[12px] text-text-muted">
                  {format(new Date(r.created_at), "d 'de' MMMM yyyy", { locale: es })}
                </span>
              </div>
              {r.comment && <p className="mt-2 font-body text-sm text-text-primary">{r.comment}</p>}
            </li>
          ))}
        </ul>
      )}
    </section>
  )
}
