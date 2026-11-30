import { useMutation, useQueryClient } from '@tanstack/react-query'
import { BadgeCheck } from 'lucide-react'
import { toast } from 'sonner'

import { setArtistEndorsement } from '@/api/admin.api'
import { Button } from '@/components/ui/button'
import { ENDORSEMENT_LABEL } from '@/constants/labels'
import { getApiErrorMessage } from '@/utils/apiError'

/** Botón del administrador para marcar o quitar el respaldo de Corpocarnaval de un artista (RF43). */
export function EndorsementToggle({ slug, endorsed }: { slug: string; endorsed: boolean }) {
  const queryClient = useQueryClient()
  const mutation = useMutation({
    // El valor viaja con la petición: la respuesta no depende del estado que tenga la página al llegar
    mutationFn: (next: boolean) => setArtistEndorsement(slug, next),
    onSuccess: async (data) => {
      await queryClient.invalidateQueries({ queryKey: ['artist', slug] })
      toast.success(data.is_endorsed ? `${ENDORSEMENT_LABEL}: marcado.` : `${ENDORSEMENT_LABEL}: quitado.`)
    },
    onError: (error) => toast.error(getApiErrorMessage(error)),
  })

  return (
    <Button
      type="button"
      variant="outline"
      className="gap-2"
      disabled={mutation.isPending}
      onClick={() => mutation.mutate(!endorsed)}
    >
      <BadgeCheck size={16} />
      {endorsed ? 'Quitar respaldo' : 'Marcar respaldo'}
    </Button>
  )
}
