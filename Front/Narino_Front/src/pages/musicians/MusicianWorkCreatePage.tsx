import { useNavigate } from 'react-router-dom'
import { useMutation, useQueryClient } from '@tanstack/react-query'
import { toast } from 'sonner'

import { createMusicalWork } from '@/api/musicians.api'
import { MusicalWorkEditor } from '@/components/musician/musical-work-editor'
import { EMPTY_WORK_FORM, toCreatePayload, type WorkForm } from '@/components/musician/musical-work-form'
import { ROUTES } from '@/constants/routes'

export default function MusicianWorkCreatePage() {
  const navigate = useNavigate()
  const queryClient = useQueryClient()

  const createMutation = useMutation({
    mutationFn: (form: WorkForm) => createMusicalWork(toCreatePayload(form)),
    onSuccess: async () => {
      await queryClient.invalidateQueries({ queryKey: ['my-musical-works'] })
      toast.success('Obra musical creada.')
      navigate(ROUTES.DASHBOARD.MUSICIAN.WORKS)
    },
    onError: (error) => {
      toast.error(error instanceof Error ? error.message : 'No fue posible crear la obra.')
    },
  })

  return (
    <MusicalWorkEditor
      heading="Añadir obra musical"
      cardTitle="Nueva obra"
      initial={EMPTY_WORK_FORM}
      submitLabel="Guardar obra"
      isPending={createMutation.isPending}
      onSubmit={(form) => createMutation.mutate(form)}
    />
  )
}
