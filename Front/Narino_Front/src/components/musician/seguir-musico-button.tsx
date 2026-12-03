import { useMutation, useQueryClient } from '@tanstack/react-query'
import { toast } from 'sonner'

import { followMusician } from '@/api/musicians.api'
import type { Recommendations, RecommendedMusician } from '@/api/recommendations.api'
import { Button } from '@/components/ui/button'
import { conSeguimiento, refrescarSeguimientos } from '@/utils/seguimientos'
import { useEsAdmin } from '@/hooks/useEsAdmin'

/**
 * «Seguir» / «Siguiendo» de un músico en una tarjeta recomendada (V-0033). Guarda lo que respondió el servidor en todas
 * las tarjetas de ese músico y deja al día el resto de las pantallas de seguimiento (V-0032).
 */
export function SeguirMusicoButton({ musico }: { musico: RecommendedMusician }) {
  const queryClient = useQueryClient()
  const esAdmin = useEsAdmin()
  const seguir = useMutation({
    // El slug viaja con la petición: el resultado se guarda en el músico correcto aunque cambie la lista
    mutationFn: (slug: string) => followMusician(slug),
    onSuccess: (res, slug) => {
      queryClient.setQueriesData<Recommendations>({ queryKey: ['recommendations'] }, (old) =>
        old && {
          ...old,
          music: old.music.map((tema) =>
            tema.musician.slug === slug ? { ...tema, musician: conSeguimiento(tema.musician, res.following) } : tema,
          ),
        },
      )
      refrescarSeguimientos(queryClient)
    },
    onError: () => toast.error('No se pudo actualizar el seguimiento.'),
  })
  // V-0035: el administrador no sigue a nadie
  if (esAdmin) return null
  return (
    <Button
      type="button"
      size="sm"
      variant={musico.is_following ? 'outline' : 'primary'}
      aria-pressed={musico.is_following}
      aria-label={musico.is_following ? `Dejar de seguir a ${musico.artistic_name}` : `Seguir a ${musico.artistic_name}`}
      disabled={seguir.isPending}
      onClick={() => seguir.mutate(musico.slug)}
    >
      {musico.is_following ? 'Siguiendo' : 'Seguir'}
    </Button>
  )
}
