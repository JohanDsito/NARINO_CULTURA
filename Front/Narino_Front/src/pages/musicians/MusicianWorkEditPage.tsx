import { Link, useNavigate, useParams } from 'react-router-dom'
import { useMutation, useQuery, useQueryClient } from '@tanstack/react-query'
import { toast } from 'sonner'

import { getMusicalWork, updateMusicalWork } from '@/api/musicians.api'
import { FormSkeleton } from '@/components/layout/skeletons/form-skeleton'
import { MusicalWorkEditor } from '@/components/musician/musical-work-editor'
import { formFromWork, toUpdatePayload, type WorkForm } from '@/components/musician/musical-work-form'
import { ROUTES } from '@/constants/routes'

export default function MusicianWorkEditPage() {
  const { id } = useParams<{ id: string }>()
  const navigate = useNavigate()
  const queryClient = useQueryClient()

  const { data: work, isLoading, isError } = useQuery({
    queryKey: ['musical-work', id],
    queryFn: () => getMusicalWork(id!),
    enabled: Boolean(id),
  })

  const updateMutation = useMutation({
    mutationFn: (form: WorkForm) => updateMusicalWork(work!.id, toUpdatePayload(form)),
    onSuccess: async () => {
      await queryClient.invalidateQueries({ queryKey: ['my-musical-works'] })
      await queryClient.invalidateQueries({ queryKey: ['musical-work', id] })
      toast.success('Obra actualizada.')
      navigate(ROUTES.DASHBOARD.MUSICIAN.WORKS)
    },
    onError: (error) => {
      toast.error(error instanceof Error ? error.message : 'No fue posible actualizar la obra.')
    },
  })

  if (isLoading) return <FormSkeleton label="Cargando obra..." />

  if (isError || !work) {
    return (
      <div className="min-h-screen pt-24 flex flex-col items-center gap-4">
        <p className="text-text-secondary">No se encontró la obra.</p>
        <Link to={ROUTES.DASHBOARD.MUSICIAN.WORKS} className="text-sm hover:underline">
          ← Volver a mis obras
        </Link>
      </div>
    )
  }

  // `key` reinicia el formulario si se navega a otra obra sin desmontar la página.
  return (
    <MusicalWorkEditor
      key={work.id}
      heading="Editar obra musical"
      cardTitle={work.title}
      initial={formFromWork(work)}
      submitLabel="Guardar cambios"
      isPending={updateMutation.isPending}
      onSubmit={(form) => updateMutation.mutate(form)}
    />
  )
}
