import { useMutation, useQueryClient, type QueryKey } from '@tanstack/react-query'
import { toast } from 'sonner'

import { getApiErrorMessage } from '@/utils/apiError'

/**
 * Subir la foto del perfil (artista o músico): el mismo flujo en los dos paneles. Sin perfil guardado (sin slug)
 * avisa que primero hay que guardarlo; al terminar refresca el perfil y lo confirma.
 */
export function useProfileImageUpload({
  slug,
  profileQueryKey,
  upload,
}: {
  slug: string | undefined
  /** Clave de la consulta del perfil propio, que se refresca al terminar. */
  profileQueryKey: QueryKey
  upload: (slug: string, file: File) => Promise<unknown>
}) {
  const queryClient = useQueryClient()
  return useMutation({
    mutationFn: (file: File) => {
      if (!slug) throw new Error('Guarda el perfil antes de subir una foto.')
      return upload(slug, file)
    },
    onSuccess: async () => {
      await queryClient.invalidateQueries({ queryKey: profileQueryKey })
      toast.success('Foto de perfil actualizada.')
    },
    onError: (error) => toast.error(getApiErrorMessage(error)),
  })
}
