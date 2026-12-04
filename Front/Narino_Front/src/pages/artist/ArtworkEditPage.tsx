import { useEffect } from 'react'
import { useParams, useNavigate } from 'react-router-dom'
import { useQuery, useMutation } from '@tanstack/react-query'
import { FormProvider, useForm } from 'react-hook-form'
import { zodResolver } from '@hookform/resolvers/zod'
import { z } from 'zod'
import { toast } from 'sonner'
import { getArtworkById, updateArtwork, deleteArtwork, getArtworkCategories } from '@/api/artworks.api'
import { Button } from '@/components/ui/button'
import { Input } from '@/components/ui/input'
import { Label } from '@/components/ui/label'
import { Textarea } from '@/components/ui/textarea'
import { PageShell } from '@/components/layout/page-shell'
import { FormSkeleton } from '@/components/layout/skeletons/form-skeleton'
import { ROUTES } from '@/constants/routes'
import { LARGO, MONTO, SUBIDA } from '@/constants/limites'
import { IMAGEN, imagenOpcional } from '@/utils/archivos'
import { MEDIDAS_VACIAS, medidasDe, medidasPayload, medidasSchema } from '@/utils/medidas'
import { MedidasDeLaObra } from '@/components/artist/medidas-de-la-obra'

const schema = z.object({
  title: z.string().min(1, 'El título es requerido'),
  description: z.string().min(10, 'La descripción debe tener al menos 10 caracteres'),
  category: z.string().optional(),
  price: z.number().positive(MONTO.mensajePrecioObraMinimo).max(MONTO.maximo, MONTO.mensajePrecioObraMaximo).optional(),
  technique: z.string().optional(),
  dimensions: z.string().optional(),
  material: z.string().optional(),
  main_image: imagenOpcional,
}).extend(medidasSchema.shape)

type FormData = z.infer<typeof schema>

export default function ArtworkEditPage() {
  const { id } = useParams<{ id: string }>()
  const navigate = useNavigate()

  const { data: categories = [] } = useQuery({
    queryKey: ['artwork-categories'],
    queryFn: () => getArtworkCategories(),
    staleTime: 60 * 60 * 1000,
  })

  const { data: artwork, isLoading } = useQuery({
    queryKey: ['artwork', id],
    queryFn: () => getArtworkById(id!),
    enabled: Boolean(id),
  })

  const form = useForm<FormData>({
    resolver: zodResolver(schema),
    defaultValues: MEDIDAS_VACIAS,
  })
  const {
    register,
    handleSubmit,
    reset,
    formState: { errors, isDirty },
  } = form

  useEffect(() => {
    if (artwork) {
      reset({
        title: artwork.title,
        description: artwork.description,
        category: artwork.category ? String(artwork.category) : '',
        price: parseFloat(artwork.price),
        technique: artwork.technique,
        dimensions: artwork.dimensions,
        material: artwork.material,
        ...medidasDe(artwork),
      })
    }
  }, [artwork, reset])

  const updateMutation = useMutation({
    mutationFn: ({ height_cm, width_cm, depth_cm, weight_kg, is_fragile, ...data }: FormData) =>
      updateArtwork(
        id!,
        {
          ...data,
          category: data.category ? Number(data.category) : undefined,
          main_image: data.main_image?.[0],
        },
        medidasPayload({ height_cm, width_cm, depth_cm, weight_kg, is_fragile }),
      ),
    onSuccess: () => {
      toast.success('Obra actualizada correctamente')
      navigate(ROUTES.DASHBOARD.ARTWORKS)
    },
    onError: () => toast.error('No se pudo actualizar la obra.'),
  })

  const deleteMutation = useMutation({
    mutationFn: () => deleteArtwork(id!),
    onSuccess: () => {
      toast.success('Obra eliminada')
      navigate(ROUTES.DASHBOARD.ARTWORKS)
    },
    onError: () => toast.error('No se pudo eliminar la obra.'),
  })

  const handleDelete = () => {
    if (window.confirm('¿Estás seguro de que deseas eliminar esta obra? Esta acción no se puede deshacer.')) {
      deleteMutation.mutate()
    }
  }

  if (isLoading) return <FormSkeleton label="Cargando obra…" campos={8} />

  return (
    <div className="min-h-screen pt-16">
      <PageShell
        title="Editar obra"
        subtitle={artwork?.title ?? ''}
      />

      <div className="mx-auto max-w-2xl px-6 py-8">
        <FormProvider {...form}>
          <form onSubmit={handleSubmit((data) => updateMutation.mutate(data))} className="space-y-5">
            <div className="space-y-1.5">
              <Label htmlFor="title">Título *</Label>
              <Input id="title" maxLength={LARGO.tituloObra} {...register('title')} />
              {errors.title && <p className="font-body text-[12px] text-error">{errors.title.message}</p>}
            </div>

            <div className="space-y-1.5">
              <Label htmlFor="description">Descripción *</Label>
              <Textarea id="description" rows={4} maxLength={LARGO.descripcionObra} {...register('description')} />
              {errors.description && <p className="font-body text-[12px] text-error">{errors.description.message}</p>}
            </div>

            <div className="grid grid-cols-2 gap-4">
              <div className="space-y-1.5">
                <Label htmlFor="category">Categoría</Label>
                <select
                  id="category"
                  {...register('category')}
                  className="w-full rounded-input border border-border bg-bg-card px-3 py-2 font-body text-sm text-text-primary focus:outline-none focus:ring-2 focus:ring-oro/50"
                >
                  <option value="">Sin categoría</option>
                  {categories.map((cat) => (
                    <option key={cat.id} value={cat.id}>{cat.name}</option>
                  ))}
                </select>
              </div>
              <div className="space-y-1.5">
                <Label htmlFor="price">Precio (COP)</Label>
                <Input id="price" type="number" min={0} step={1000} max={MONTO.maximo} {...register('price', { setValueAs: (v: string) => v === '' ? undefined : Number(v) })} />
              </div>
            </div>

            <div className="grid grid-cols-2 gap-4">
              <div className="space-y-1.5">
                <Label htmlFor="technique">Técnica</Label>
                <Input id="technique" maxLength={LARGO.tecnica} placeholder="Ej: Óleo sobre lienzo" {...register('technique')} />
              </div>
              <div className="space-y-1.5">
                <Label htmlFor="dimensions">Dimensiones</Label>
                <Input id="dimensions" maxLength={LARGO.dimensiones} placeholder="Ej: 40x60 cm" {...register('dimensions')} />
              </div>
            </div>

            <div className="space-y-1.5">
              <Label htmlFor="material">Material</Label>
              <Input id="material" maxLength={LARGO.material} placeholder="Ej: Lienzo, madera" {...register('material')} />
            </div>

            <MedidasDeLaObra />

            <div className="space-y-1.5">
              <Label htmlFor="main_image">Cambiar imagen principal</Label>
              <Input
                id="main_image"
                type="file"
                accept={IMAGEN.accept}
                aria-describedby="main_image-aviso"
                {...register('main_image')}
              />
              <p id="main_image-aviso" className="text-xs text-text-secondary">{SUBIDA.avisoImagen}</p>
              {errors.main_image && <p className="text-xs text-error">{errors.main_image.message}</p>}
            </div>

            <div className="flex gap-3 pt-2">
              <Button
                type="submit"
                variant="primary"
                className="flex-1"
                disabled={!isDirty || updateMutation.isPending}
              >
                {updateMutation.isPending ? 'Guardando…' : 'Guardar cambios'}
              </Button>
              <Button
                type="button"
                variant="secondary"
                className="text-error border-error/30 hover:bg-error/5"
                onClick={handleDelete}
                disabled={deleteMutation.isPending}
              >
                {deleteMutation.isPending ? 'Eliminando…' : 'Eliminar obra'}
              </Button>
            </div>
          </form>
        </FormProvider>
      </div>
    </div>
  )
}
