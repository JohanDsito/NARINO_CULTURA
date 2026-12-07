import { useMutation, useQueryClient } from '@tanstack/react-query'
import { Sparkles } from 'lucide-react'
import { toast } from 'sonner'

import { decideAiSuggestion } from '@/api/artworks.api'
import { tieneSugerencia } from '@/components/artworks/tiene-sugerencia'
import { Button } from '@/components/ui/button'
import type { Artwork } from '@/types'
import { getApiErrorMessage } from '@/utils/apiError'

/**
 * La descripción que sugirió la IA, solo para quien hizo la obra (#S2). Nunca reemplaza sola la suya: el artista la
 * lee, marcada como sugerida, y decide si la usa o la descarta. En público la obra muestra solo la del artista.
 */
export function SugerenciaIA({ artwork }: { artwork: Artwork }) {
  const queryClient = useQueryClient()
  const decidir = useMutation({
    mutationFn: (accept: boolean) => decideAiSuggestion(artwork.id, accept),
    onSuccess: async (_, accept) => {
      await queryClient.invalidateQueries({ queryKey: ['artwork', String(artwork.id)] })
      toast.success(accept ? 'Ahora es la descripción de tu obra.' : 'Descartamos la sugerencia.')
    },
    onError: (error) => toast.error(getApiErrorMessage(error)),
  })

  if (!tieneSugerencia(artwork)) return null
  return (
    <section aria-label="Descripción sugerida con IA" className="space-y-3 rounded-card border border-dashed border-magenta/40 bg-magenta/5 p-4">
      <p className="flex items-center gap-1.5 font-body text-[11px] font-semibold uppercase tracking-widest text-magenta">
        <Sparkles size={14} aria-hidden /> Sugerida con IA · solo tú la ves
      </p>
      <p className="font-body text-[15px] leading-relaxed text-text-primary">{artwork.ai_description}</p>
      <p className="font-body text-xs text-text-muted">Revísala antes de usarla: la IA puede equivocarse.</p>
      <div className="flex flex-wrap gap-2">
        <Button size="sm" disabled={decidir.isPending} onClick={() => decidir.mutate(true)}>
          Usar esta descripción
        </Button>
        <Button size="sm" variant="outline" disabled={decidir.isPending} onClick={() => decidir.mutate(false)}>
          Descartar
        </Button>
      </div>
    </section>
  )
}
