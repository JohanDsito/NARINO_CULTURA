import { useRef, useState } from 'react'
import { Link, useNavigate, useParams } from 'react-router-dom'
import { useMutation, useQuery, useQueryClient } from '@tanstack/react-query'
import { useForm } from 'react-hook-form'
import { z } from 'zod'
import { zodResolver } from '@hookform/resolvers/zod'
import { ArrowLeft, CalendarPlus, ImagePlus, Save, Sparkles, X, Link2 } from 'lucide-react'
import { toast } from 'sonner'

import { eventsApi, type CreateEventPayload, type Event, type FlyerSuggestion } from '@/api/events.api'
import { FormSkeleton } from '@/components/layout/skeletons/form-skeleton'
import { ROUTES } from '@/constants/routes'
import { Button } from '@/components/ui/button'
import { ConfirmDialog } from '@/components/ui/confirm-dialog'
import { Card, CardContent, CardHeader, CardTitle } from '@/components/ui/card'
import { Input } from '@/components/ui/input'
import { Label } from '@/components/ui/label'
import { Select } from '@/components/ui/select'
import { Textarea } from '@/components/ui/textarea'
import { getApiErrorMessage } from '@/utils/apiError'
import { EVENT_TYPES } from '@/constants/labels'
import { LARGO, SUBIDA } from '@/constants/limites'
import { AFICHE, errorDeArchivo } from '@/utils/archivos'
import { getArtistDiscipline } from '@/utils/artistDiscipline'
import { useAuthStore } from '@/store/authStore'
import { isHttpUrl } from '@/utils/safeUrl'
import { localInputToIso, toLocalInput } from '@/utils/datetime'
import { enumerarEnEspanol } from '@/utils/enumerar'

const schema = z.object({
  title: z.string().min(1, 'El nombre del evento es obligatorio.'),
  event_type: z.string().min(1, 'Selecciona un tipo de evento.'),
  location: z.string().min(1, 'El lugar es obligatorio.'),
  start_date: z.string().min(1, 'La fecha es obligatoria.'),
  // Los campos opcionales del formulario siempre traen texto ('' si están vacíos)
  end_date: z.string(),
  description: z.string(),
  // http(s) con dominio, como el backend: z.url() aceptaría también javascript: o data:
  ticket_url: z
    .string()
    .refine((v) => v === '' || isHttpUrl(v), 'Ingresa una URL válida que empiece por http:// o https://.'),
})

type FormValues = z.infer<typeof schema>

/** Campos que la lectura del afiche puede llenar, con el nombre que se usa al preguntar si se reemplazan. */
type FlyerField = 'title' | 'location' | 'description' | 'event_type' | 'start_date' | 'end_date'
const FLYER_FIELD_NAMES: Record<FlyerField, string> = {
  title: 'el nombre',
  location: 'el lugar',
  description: 'la descripción',
  event_type: 'el tipo',
  start_date: 'la fecha de inicio',
  end_date: 'la fecha de fin',
}

/** Lo que el afiche propone para cada campo, en el formato del formulario. */
function proposedValues(s: FlyerSuggestion): [FlyerField, string][] {
  const proposed: [FlyerField, string | undefined][] = [
    ['title', s.title],
    ['location', s.location],
    ['description', s.description],
    ['event_type', s.event_type],
    ['start_date', s.start ? toLocalInput(s.start) : undefined],
    // El fin solo si viene después del inicio
    ['end_date', s.start && s.end && s.end > s.start ? toLocalInput(s.end) : undefined],
  ]
  return proposed.filter((entry): entry is [FlyerField, string] => entry[1] !== undefined)
}

const EMPTY: FormValues = {
  title: '',
  event_type: '',
  location: '',
  start_date: '',
  end_date: '',
  description: '',
  ticket_url: '',
}

/** Valores del formulario a partir de un evento guardado (fechas en la hora local de quien edita). */
function toFormValues(event: Event): FormValues {
  return {
    title: event.title,
    event_type: event.event_type,
    location: event.location,
    start_date: toLocalInput(new Date(event.start_date)),
    end_date: toLocalInput(new Date(event.end_date)),
    description: event.description,
    ticket_url: event.ticket_url ?? '',
  }
}

export default function ArtistEventCreatePage() {
  const { id } = useParams<{ id: string }>()
  const editing = Boolean(id)
  const navigate = useNavigate()
  const queryClient = useQueryClient()
  const userId = useAuthStore((s) => s.user?.id ?? '')
  const discipline = getArtistDiscipline(userId)
  const dashboardPath = discipline === 'musico' ? '/dashboard/musician/profile' : '/dashboard/profile'
  // Al editar, volver y cancelar llevan al evento; al crear, al panel
  const backPath = editing ? ROUTES.EVENT_DETAIL(id!) : dashboardPath

  const [flyerFile, setFlyerFile] = useState<File | null>(null)
  const [flyerPreview, setFlyerPreview] = useState<string | null>(null)
  const [flyerTab, setFlyerTab] = useState<'url' | 'file'>('url')
  const [flyerUrl, setFlyerUrl] = useState('')
  const fileInputRef = useRef<HTMLInputElement>(null)
  // El flyer elegido ahora: si cambia mientras la IA lee, la respuesta que llegue tarde no se aplica
  const currentFlyer = useRef<File | null>(null)
  const [flyerNotice, setFlyerNotice] = useState<string | null>(null)
  const [flyerError, setFlyerError] = useState<string | null>(null)
  // Lectura que cambiaría lo ya escrito: espera a que la persona decida
  const [pendingFlyer, setPendingFlyer] = useState<{ proposed: [FlyerField, string][]; conflicts: FlyerField[] } | null>(
    null,
  )

  const eventQuery = useQuery({
    queryKey: ['event', id],
    queryFn: async () => (await eventsApi.getEventById(id!)).data,
    enabled: editing,
  })
  const event = eventQuery.data

  const {
    register,
    handleSubmit,
    getValues,
    setValue,
    formState: { errors, dirtyFields },
  } = useForm<FormValues>({
    resolver: zodResolver(schema),
    defaultValues: EMPTY,
    // Al editar, el formulario arranca con el evento guardado
    values: event ? toFormValues(event) : undefined,
    mode: 'onTouched',
  })

  /** Imagen elegida en el formulario (archivo o URL), o nada si no se tocó. */
  const chosenImage = (): Pick<CreateEventPayload, 'flyer' | 'image_url'> => ({
    flyer: flyerTab === 'file' ? (flyerFile ?? undefined) : undefined,
    image_url: flyerTab === 'url' && flyerUrl.trim() ? flyerUrl.trim() : undefined,
  })

  /** PATCH con solo lo que cambió: lo que la persona no tocó no se reenvía. */
  const changes = (values: FormValues): Partial<CreateEventPayload> => {
    const payload: Partial<CreateEventPayload> = {}
    if (dirtyFields.title) payload.title = values.title.trim()
    if (dirtyFields.event_type) payload.event_type = values.event_type
    if (dirtyFields.location) payload.location = values.location.trim()
    if (dirtyFields.description) payload.description = values.description.trim()
    if (dirtyFields.ticket_url) payload.ticket_url = values.ticket_url.trim()
    if (dirtyFields.start_date) payload.start_date = localInputToIso(values.start_date)
    if (dirtyFields.end_date) payload.end_date = localInputToIso(values.end_date || values.start_date)
    const image = chosenImage()
    if (image.flyer) payload.flyer = image.flyer
    if (image.image_url) payload.image_url = image.image_url
    return payload
  }

  const mutation = useMutation({
    mutationFn: (values: FormValues) => {
      if (editing) return eventsApi.updateEvent(id!, changes(values))
      return eventsApi.createArtistEvent({
        title: values.title.trim(),
        event_type: values.event_type,
        location: values.location.trim(),
        // Fechas en UTC: el backend las leería en hora de Bogotá si llegan sin zona
        start_date: localInputToIso(values.start_date),
        end_date: localInputToIso(values.end_date || values.start_date),
        description: values.description.trim(),
        ticket_url: values.ticket_url.trim() || undefined,
        ...chosenImage(),
        is_published: false,
      })
    },
    onSuccess: () => {
      if (editing) {
        queryClient.invalidateQueries({ queryKey: ['event', id] })
        queryClient.invalidateQueries({ queryKey: ['events'] })
        toast.success('Guardamos los cambios del evento.')
        navigate(ROUTES.EVENT_DETAIL(id!))
        return
      }
      toast.success('Evento enviado para aprobación', {
        description:
          'Tu evento fue recibido correctamente. El administrador lo revisará antes de publicarlo en el calendario.',
        duration: 6000,
      })
      navigate(backPath)
    },
    onError: (error) => {
      toast.error(getApiErrorMessage(error))
    },
  })

  const onSubmit = handleSubmit((values) => {
    if (editing && Object.keys(changes(values)).length === 0) {
      toast.info('No cambiaste nada.')
      return
    }
    mutation.mutate(values)
  })

  /** Llena lo vacío (o todo, si la persona eligió reemplazar) y explica qué se hizo. */
  const applyFlyer = (proposed: [FlyerField, string][], conflicts: FlyerField[], replace: boolean) => {
    setPendingFlyer(null)
    for (const [field, value] of proposed) {
      if (replace || getValues(field).trim() === '') setValue(field, value, { shouldDirty: true, shouldValidate: true })
    }
    const kept = conflicts.length > 0 && !replace
    const whatWeDid = kept
      ? 'Llenamos lo que estaba vacío con lo que leímos del afiche y conservamos lo que ya escribiste.'
      : 'Llenamos el formulario con lo que leímos del afiche.'
    const noDate = getValues('start_date') === '' ? ' No encontramos la fecha: elígela tú.' : ''
    setFlyerNotice(`${whatWeDid} Revisa los datos antes de enviar.${noDate}`)
  }

  const readFlyer = useMutation({
    mutationFn: (file: File) => eventsApi.extractFromFlyer(file),
    onSuccess: (suggestion, file) => {
      if (currentFlyer.current !== file) return
      if (!suggestion.readByAi) {
        setFlyerNotice('Ahora no podemos leer afiches. Completa los datos a mano.')
        return
      }
      const proposed = proposedValues(suggestion)
      const conflicts = proposed
        .filter(([field, value]) => {
          const current = getValues(field).trim()
          return current !== '' && current !== value.trim()
        })
        .map(([field]) => field)
      if (conflicts.length > 0) setPendingFlyer({ proposed, conflicts })
      else applyFlyer(proposed, conflicts, false)
    },
    onError: (error, file) => {
      if (currentFlyer.current !== file) return
      setFlyerError(getApiErrorMessage(error))
    },
  })

  const readFlyerWithAi = () => {
    const file = flyerFile!
    setFlyerNotice(null)
    setFlyerError(null)
    readFlyer.mutate(file)
  }

  const handleFlyerChange = (e: React.ChangeEvent<HTMLInputElement>) => {
    const file = e.target.files?.[0]
    if (!file) return
    setFlyerNotice(null)
    // Mismo formato y tope que el backend: lo que va a rechazar no se elige
    const problema = errorDeArchivo(file, [AFICHE])
    setFlyerError(problema)
    if (problema) {
      e.target.value = ''
      return
    }
    currentFlyer.current = file
    setFlyerFile(file)
    setFlyerPreview(URL.createObjectURL(file))
  }

  const removeFlyerFile = () => {
    currentFlyer.current = null
    setFlyerNotice(null)
    setFlyerError(null)
    setFlyerFile(null)
    setFlyerPreview(null)
    // El input de archivo está siempre montado (solo cambia la vista de arriba)
    fileInputRef.current!.value = ''
  }

  if (editing && eventQuery.isLoading) return <FormSkeleton label="Cargando evento…" campos={8} className="max-w-3xl" />
  if (editing && (!event || event.organizer.id !== userId || event.is_published)) {
    return (
      <div className="min-h-screen pt-24 flex flex-col items-center gap-4 px-6 text-center">
        <p className="font-body text-text-muted">
          {event ? 'Solo puedes editar tus eventos mientras están en revisión.' : 'No se encontró este evento.'}
        </p>
        <Link to={event ? ROUTES.EVENT_DETAIL(event.id) : ROUTES.EVENTS} className="text-tomate hover:underline font-body text-sm">
          {event ? 'Ver el evento' : '← Volver a eventos'}
        </Link>
      </div>
    )
  }

  return (
    <div className="min-h-screen pt-16">
      <div className="mx-auto flex w-full max-w-3xl flex-col gap-6 px-6 py-8 md:px-10">
        <section className="flex flex-col gap-4 sm:flex-row sm:items-end sm:justify-between">
          <div>
            <p className="text-sm font-medium text-text-secondary">Panel de artista</p>
            <h1 className="text-3xl font-semibold tracking-tight text-text-primary">
              {editing ? 'Editar evento' : 'Crear evento'}
            </h1>
          </div>
          <Button asChild variant="outline">
            <Link to={backPath} className="gap-2">
              <ArrowLeft size={16} />
              Volver
            </Link>
          </Button>
        </section>

        <Card>
          <CardHeader>
            <CardTitle nivel={2} className="flex items-center gap-2 text-lg">
              <CalendarPlus size={18} />
              Información del evento
            </CardTitle>
          </CardHeader>
          <CardContent>
            <form
              className="grid gap-4 md:grid-cols-2"
              onSubmit={onSubmit}
            >
              {/* Nombre */}
              <div className="space-y-1 md:col-span-2">
                <Label htmlFor="title">Nombre del evento *</Label>
                <Input id="title" maxLength={LARGO.nombreEvento} placeholder="Ej: Concierto de música andina" {...register('title')} />
                {errors.title && <p className="text-xs text-error">{errors.title.message}</p>}
              </div>

              {/* Tipo */}
              <div className="space-y-1">
                <Label htmlFor="event_type">Tipo de evento *</Label>
                <Select id="event_type" {...register('event_type')}>
                  <option value="">Selecciona un tipo</option>
                  {EVENT_TYPES.map((t) => (
                    <option key={t.value} value={t.value}>
                      {t.label}
                    </option>
                  ))}
                </Select>
                {errors.event_type && (
                  <p className="text-xs text-error">{errors.event_type.message}</p>
                )}
              </div>

              {/* Lugar */}
              <div className="space-y-1">
                <Label htmlFor="location">Lugar *</Label>
                <Input id="location" maxLength={LARGO.lugarEvento} placeholder="Ej: Teatro Imperial, Pasto" {...register('location')} />
                {errors.location && (
                  <p className="text-xs text-error">{errors.location.message}</p>
                )}
              </div>

              {/* Fecha inicio */}
              <div className="space-y-1">
                <Label htmlFor="start_date">Fecha y hora de inicio *</Label>
                <Input id="start_date" type="datetime-local" {...register('start_date')} />
                {errors.start_date && (
                  <p className="text-xs text-error">{errors.start_date.message}</p>
                )}
              </div>

              {/* Fecha fin */}
              <div className="space-y-1">
                <Label htmlFor="end_date">Fecha y hora de fin</Label>
                <Input id="end_date" type="datetime-local" {...register('end_date')} />
              </div>

              {/* Descripción */}
              <div className="space-y-1 md:col-span-2">
                <Label htmlFor="description">Descripción</Label>
                <Textarea
                  id="description"
                  maxLength={LARGO.descripcionEvento}
                  rows={4}
                  placeholder="Cuéntanos sobre tu evento..."
                  {...register('description')}
                />
              </div>

              {/* Link de entradas */}
              <div className="space-y-1 md:col-span-2">
                <Label htmlFor="ticket_url">
                  Link de compra de entradas{' '}
                  <span className="text-text-secondary font-normal">(opcional)</span>
                </Label>
                <Input
                  id="ticket_url"
                  maxLength={LARGO.enlaceEntradas}
                  type="url"
                  placeholder="https://tuboleta.com/..."
                  {...register('ticket_url')}
                />
                {errors.ticket_url && (
                  <p className="text-xs text-error">{errors.ticket_url.message}</p>
                )}
              </div>

              {/* Flyer */}
              <div className="space-y-2 md:col-span-2">
                <Label>
                  Flyer promocional{' '}
                  <span className="text-text-secondary font-normal">(opcional)</span>
                </Label>

                {/* Pestañas URL / Archivo */}
                <div className="flex gap-1 rounded-lg border border-border bg-bg-subtle/40 p-1 w-fit">
                  <button
                    type="button"
                    onClick={() => setFlyerTab('url')}
                    className={[
                      'flex items-center gap-1.5 rounded-md px-3 py-1.5 text-xs font-medium transition-colors',
                      flyerTab === 'url'
                        ? 'bg-bg text-text-primary shadow-sm'
                        : 'text-text-secondary hover:text-text-primary',
                    ].join(' ')}
                  >
                    <Link2 size={12} /> URL de imagen
                  </button>
                  <button
                    type="button"
                    onClick={() => setFlyerTab('file')}
                    className={[
                      'flex items-center gap-1.5 rounded-md px-3 py-1.5 text-xs font-medium transition-colors',
                      flyerTab === 'file'
                        ? 'bg-bg text-text-primary shadow-sm'
                        : 'text-text-secondary hover:text-text-primary',
                    ].join(' ')}
                  >
                    <ImagePlus size={12} /> Subir archivo
                  </button>
                </div>

                {flyerTab === 'url' ? (
                  <div className="space-y-2">
                    <Input
                      type="url"
                      placeholder="https://drive.google.com/... o enlace directo a la imagen"
                      value={flyerUrl}
                      onChange={(e) => setFlyerUrl(e.target.value)}
                    />
                    {flyerUrl && (
                      <div className="relative w-full max-w-xs">
                        <img
                          src={flyerUrl}
                          alt="Vista previa"
                          className="w-full rounded-lg border border-border object-cover"
                          style={{ maxHeight: '200px' }}
                          onError={(e) => { (e.target as HTMLImageElement).style.display = 'none' }}
                        />
                      </div>
                    )}
                  </div>
                ) : (
                  <>
                    {flyerPreview ? (
                      <div className="relative w-full max-w-xs">
                        <img
                          src={flyerPreview}
                          alt="Vista previa del flyer"
                          className="w-full rounded-lg border border-border object-cover"
                          style={{ maxHeight: '240px' }}
                        />
                        <button
                          type="button"
                          onClick={removeFlyerFile}
                          aria-label="Quitar flyer"
                          className="absolute -right-2 -top-2 flex h-6 w-6 items-center justify-center rounded-full bg-tomate-fill text-on-tomate hover:bg-tomate-fill/90"
                        >
                          <X size={12} />
                        </button>
                        <p className="mt-1 text-xs text-text-secondary truncate">{flyerFile?.name}</p>
                        <Button
                          type="button"
                          variant="secondary"
                          size="sm"
                          className="mt-3 gap-2"
                          onClick={readFlyerWithAi}
                          disabled={readFlyer.isPending}
                        >
                          <Sparkles size={14} />
                          {readFlyer.isPending ? 'Leyendo el afiche…' : 'Leer afiche con IA'}
                        </Button>
                      </div>
                    ) : (
                      <button
                        type="button"
                        onClick={() => fileInputRef.current?.click()}
                        className="flex w-full cursor-pointer flex-col items-center gap-2 rounded-lg border-2 border-dashed border-border px-6 py-8 text-center transition-colors hover:border-tierra hover:bg-tierra/5"
                      >
                        <ImagePlus size={28} className="text-text-secondary" />
                        <span className="text-sm font-medium text-text-primary">
                          Subir flyer desde tu computador
                        </span>
                        <span className="text-xs text-text-secondary">
                          {SUBIDA.avisoAfiche}
                        </span>
                      </button>
                    )}
                    <p className="text-xs text-text-secondary">
                      Con el afiche subido, "Leer afiche con IA" llena el nombre, el lugar y la fecha por ti. Tú
                      revisas todo antes de enviar.
                    </p>
                    {flyerNotice && (
                      <p role="status" className="text-xs text-azul">
                        {flyerNotice}
                      </p>
                    )}
                    {flyerError && (
                      <p role="alert" className="text-xs text-error">
                        {flyerError}
                      </p>
                    )}
                  </>
                )}

                <input
                  ref={fileInputRef}
                  type="file"
                  accept={AFICHE.accept}
                  className="hidden"
                  onChange={handleFlyerChange}
                />
              </div>

              {/* Aviso de aprobación */}
              <div className="rounded-lg border border-oro/40 bg-oro-tint px-4 py-3 text-sm text-oro md:col-span-2">
                <strong>Nota:</strong> Tu evento será revisado por un administrador antes de
                aparecer en el calendario público. Recibirás una notificación cuando sea aprobado.
              </div>

              {/* Botones */}
              <div className="flex items-center gap-3 md:col-span-2">
                <Button type="submit" className="gap-2" disabled={mutation.isPending}>
                  <Save size={16} />
                  {mutation.isPending ? 'Enviando...' : editing ? 'Guardar cambios' : 'Enviar evento'}
                </Button>
                <Button asChild variant="outline">
                  <Link to={backPath}>Cancelar</Link>
                </Button>
              </div>
            </form>
          </CardContent>
        </Card>
      </div>

      <ConfirmDialog
        open={pendingFlyer !== null}
        title="¿Reemplazar lo que ya escribiste?"
        description={
          pendingFlyer &&
          `El afiche trae otros datos para ${enumerarEnEspanol(pendingFlyer.conflicts.map((f) => FLYER_FIELD_NAMES[f]))}. ` +
            'Si no los reemplazas, solo llenamos lo que está vacío.'
        }
        confirmLabel="Reemplazar"
        cancelLabel="Conservar lo mío"
        onConfirm={() => applyFlyer(pendingFlyer!.proposed, pendingFlyer!.conflicts, true)}
        onCancel={() => applyFlyer(pendingFlyer!.proposed, pendingFlyer!.conflicts, false)}
      />
    </div>
  )
}
