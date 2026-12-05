import { Link, useNavigate } from 'react-router-dom'
import { useMutation, useQuery, useQueryClient } from '@tanstack/react-query'
import { FormProvider, useForm } from 'react-hook-form'
import { z } from 'zod'
import { zodResolver } from '@hookform/resolvers/zod'
import { ArrowLeft, ImagePlus, Save } from 'lucide-react'
import { toast } from 'sonner'

import { createArtwork, getArtworkCategories } from '@/api/artworks.api'
import { Button } from '@/components/ui/button'
import { Card, CardContent, CardHeader, CardTitle } from '@/components/ui/card'
import { Input } from '@/components/ui/input'
import { Label } from '@/components/ui/label'
import { Select } from '@/components/ui/select'
import { Textarea } from '@/components/ui/textarea'
import { getApiErrorMessage } from '@/utils/apiError'
import { missingSaleData } from '@/api/shipping.api'
import { FaltanDatosParaVender } from '@/components/artist/faltan-datos-para-vender'
import { LARGO, MONTO, SUBIDA } from '@/constants/limites'
import { IMAGEN, imagenOpcional } from '@/utils/archivos'
import { MEDIDAS_VACIAS, medidasPayload, medidasSchema } from '@/utils/medidas'
import { MedidasDeLaObra } from '@/components/artist/medidas-de-la-obra'

const schema = z.object({
  title: z.string().min(1, 'El título es obligatorio.'),
  description: z.string().min(10, 'Describe la obra con al menos 10 caracteres.'),
  category: z.string().optional(),
  technique: z.string().optional(),
  price: z.number().positive(MONTO.mensajePrecioObraMinimo).max(MONTO.maximo, MONTO.mensajePrecioObraMaximo).optional(),
  dimensions: z.string().optional(),
  material: z.string().optional(),
  main_image: imagenOpcional,
}).extend(medidasSchema.shape)

type FormValues = z.infer<typeof schema>

export default function ArtworkCreatePage() {
  const navigate = useNavigate()
  const queryClient = useQueryClient()

  const form = useForm<FormValues>({
    resolver: zodResolver(schema),
    defaultValues: {
      title: '',
      description: '',
      category: '',
      technique: '',
      price: undefined,
      dimensions: '',
      material: '',
      ...MEDIDAS_VACIAS,
    },
    mode: 'onTouched',
  })
  const {
    register,
    handleSubmit,
    formState: { errors },
  } = form

  const { data: categories = [], isLoading: isLoadingCategories } = useQuery({
    queryKey: ['artwork-categories'],
    queryFn: () => getArtworkCategories(),
  })

  const mutation = useMutation({
    mutationFn: (values: FormValues) =>
      createArtwork({
        title: values.title.trim(),
        description: values.description.trim(),
        category: values.category ? Number(values.category) : undefined,
        technique: values.technique?.trim() || undefined,
        price: values.price,
        dimensions: values.dimensions?.trim() || undefined,
        material: values.material?.trim() || undefined,
        main_image: values.main_image?.[0],
      }, medidasPayload(values)),
    onSuccess: () => {
      void queryClient.invalidateQueries({ queryKey: ['artist-artworks'] })
      toast.success('Obra creada correctamente.')
      navigate('/dashboard/artworks')
    },
    onError: (error) => {
      // Lo que le falta para vender se explica arriba del formulario, con el enlace para completarlo
      if (!missingSaleData(error)) toast.error(getApiErrorMessage(error))
    },
  })

  return (
    <div className="min-h-screen pt-16">
      <div className="mx-auto flex w-full max-w-5xl flex-col gap-6 px-6 py-8 md:px-10">
        <div className="flex flex-col gap-4 sm:flex-row sm:items-end sm:justify-between">
          <div>
            <p className="text-sm font-medium text-text-secondary">Panel de artista</p>
            <h1 className="text-3xl font-semibold tracking-tight text-text-primary">Nueva obra</h1>
          </div>
          <Button asChild variant="outline">
            <Link to="/dashboard/artworks" className="gap-2">
              <ArrowLeft size={16} />
              Volver
            </Link>
          </Button>
        </div>

        <FaltanDatosParaVender error={mutation.error} />

        <Card>
          <CardHeader>
            <CardTitle nivel={2} className="flex items-center gap-2 text-lg">
              <ImagePlus size={18} />
              Datos de la obra
            </CardTitle>
          </CardHeader>
          <CardContent>
            <FormProvider {...form}>
              <form
                className="grid gap-4 md:grid-cols-2"
                onSubmit={handleSubmit((values) => mutation.mutate(values))}
              >
                <div className="space-y-1 md:col-span-2">
                  <Label htmlFor="title">Título *</Label>
                  <Input id="title" maxLength={LARGO.tituloObra} {...register('title')} />
                  {errors.title && <p className="text-xs text-error">{errors.title.message}</p>}
                </div>

                <div className="space-y-1 md:col-span-2">
                  <Label htmlFor="description">Descripción *</Label>
                  <Textarea id="description" rows={5} maxLength={LARGO.descripcionObra} {...register('description')} />
                  {errors.description && (
                    <p className="text-xs text-error">{errors.description.message}</p>
                  )}
                </div>

                <div className="space-y-1">
                  <Label htmlFor="category">Categoría</Label>
                  <Select id="category" {...register('category')} disabled={isLoadingCategories}>
                    <option value="">
                      {isLoadingCategories ? 'Cargando categorías...' : 'Sin categoría'}
                    </option>
                    {categories.map((cat) => (
                      <option key={cat.id} value={cat.id}>
                        {cat.name}
                      </option>
                    ))}
                  </Select>
                </div>

                <div className="space-y-1">
                  <Label htmlFor="price">Precio (COP)</Label>
                  <Input id="price" type="number" min="0" step="1000" max={MONTO.maximo} {...register('price', { setValueAs: (v: string) => v === '' ? undefined : Number(v) })} />
                  {errors.price && <p className="text-xs text-error">{errors.price.message}</p>}
                </div>

                <div className="space-y-1">
                  <Label htmlFor="technique">Técnica</Label>
                  <Input id="technique" maxLength={LARGO.tecnica} placeholder="Ej: Óleo sobre lienzo" {...register('technique')} />
                </div>

                <div className="space-y-1">
                  <Label htmlFor="dimensions">Dimensiones</Label>
                  <Input id="dimensions" maxLength={LARGO.dimensiones} placeholder="Ej: 40 × 60 cm" {...register('dimensions')} />
                </div>

                <div className="space-y-1 md:col-span-2">
                  <Label htmlFor="material">Material</Label>
                  <Input id="material" maxLength={LARGO.material} placeholder="Ej: Lienzo, madera" {...register('material')} />
                </div>

                <MedidasDeLaObra className="md:col-span-2" />

                <div className="space-y-1 md:col-span-2">
                  <Label htmlFor="main_image">Imagen principal</Label>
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

                <div className="md:col-span-2">
                  <Button type="submit" className="gap-2" disabled={mutation.isPending}>
                    <Save size={16} />
                    {mutation.isPending ? 'Guardando...' : 'Guardar obra'}
                  </Button>
                </div>
              </form>
            </FormProvider>
          </CardContent>
        </Card>
      </div>
    </div>
  )
}
