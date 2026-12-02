import { useState } from 'react'
import { useParams, Link, useLocation, useNavigate } from 'react-router-dom'
import { useQuery, useMutation, useQueryClient } from '@tanstack/react-query'
import { Calendar, MapPin, ArrowLeft, UserPlus, CalendarCheck, UserMinus, Ticket, Pencil, Trash2, Maximize2 } from 'lucide-react'
import { format } from 'date-fns'
import { es } from 'date-fns/locale'
import { toast } from 'sonner'
import { eventsApi } from '@/api/events.api'
import { Button } from '@/components/ui/button'
import { Badge } from '@/components/ui/badge'
import { ConfirmDialog } from '@/components/ui/confirm-dialog'
import { EventDetailSkeleton } from '@/components/layout/skeletons/event-detail-skeleton'
import { useAuthStore } from '@/store/authStore'
import { ROUTES } from '@/constants/routes'
import { getApiErrorMessage } from '@/utils/apiError'
import { isHttpUrl } from '@/utils/safeUrl'
import { eventType } from '@/constants/labels'

export default function EventDetailPage() {
  const { id } = useParams<{ id: string }>()
  const isAuthenticated = useAuthStore((s) => s.isAuthenticated)
  const userId = useAuthStore((s) => s.user?.id)
  const location = useLocation()
  const navigate = useNavigate()
  const queryClient = useQueryClient()
  const [now] = useState(() => Date.now())
  const [confirmDelete, setConfirmDelete] = useState(false)

  const { data: event, isLoading, isError } = useQuery({
    queryKey: ['event', id],
    queryFn: async () => {
      const res = await eventsApi.getEventById(id!)
      return res.data
    },
    enabled: Boolean(id),
  })

  // Tras inscribirse o cancelar se vuelve a pedir el evento: is_registered lo decide el servidor
  const refreshEvent = () => queryClient.invalidateQueries({ queryKey: ['event', id] })

  const registerMutation = useMutation({
    mutationFn: async () => eventsApi.registerToEvent(id!),
    onSuccess: () => {
      toast.success('¡Listo! Te inscribiste. Te recordaremos el evento un día antes.')
      return refreshEvent()
    },
    onError: (error) => toast.error(getApiErrorMessage(error)),
  })

  const unregisterMutation = useMutation({
    mutationFn: async () => eventsApi.unregisterFromEvent(id!),
    onSuccess: () => {
      toast.success('Cancelaste tu inscripción')
      return refreshEvent()
    },
    onError: (error) => toast.error(getApiErrorMessage(error)),
  })

  // Borrar el evento: solo quien lo organiza (o un administrador) puede hacerlo
  const deleteMutation = useMutation({
    mutationFn: async () => eventsApi.deleteEvent(id!),
    onSuccess: () => {
      queryClient.invalidateQueries({ queryKey: ['events'] })
      toast.success('Evento borrado.')
      navigate(ROUTES.EVENTS)
    },
    onError: (error) => {
      setConfirmDelete(false)
      toast.error(getApiErrorMessage(error))
    },
  })

  if (isLoading) return <EventDetailSkeleton label="Cargando evento…" />

  if (isError || !event) {
    return (
      <div className="min-h-screen pt-24 flex flex-col items-center gap-4">
        <p className="text-text-muted font-body">No se encontró este evento.</p>
        <Link to={ROUTES.EVENTS} className="text-tomate hover:underline font-body text-sm">
          ← Volver a eventos
        </Link>
      </div>
    )
  }

  const startDate = new Date(event.start_date)
  const endDate = new Date(event.end_date)
  const typeLabel = eventType(event.event_type).label
  const hasEnded = endDate.getTime() < now
  const busy = registerMutation.isPending || unregisterMutation.isPending
  const isOrganizer = Boolean(userId) && event.organizer.id === userId
  // Solo un enlace http(s) válido y mientras el evento no haya terminado (igual que la app)
  const ticketUrl = !hasEnded && event.ticket_url && isHttpUrl(event.ticket_url) ? event.ticket_url : null
  // Solo http(s): el afiche se abre como enlace
  const posterUrl = event.image_url && isHttpUrl(event.image_url) ? event.image_url : null

  return (
    <div className="min-h-screen pt-16">
      <div className="mx-auto max-w-4xl px-6 py-8">
        {/* Breadcrumb */}
        <Link
          to={ROUTES.EVENTS}
          className="inline-flex items-center gap-1.5 text-text-muted hover:text-tomate font-body text-sm no-underline transition-colors mb-8"
        >
          <ArrowLeft size={14} /> Eventos
        </Link>

        {/* Afiche: entero, sin recortes, sobre una copia desenfocada que llena los lados; abre la imagen completa */}
        {posterUrl && (
          <a
            href={posterUrl}
            target="_blank"
            rel="noopener noreferrer"
            aria-label="Ver el afiche completo"
            className="group relative block w-full h-[28rem] rounded-card overflow-hidden mb-8 bg-bg-card"
          >
            <img src={posterUrl} alt="" aria-hidden="true" className="absolute inset-0 w-full h-full object-cover blur-2xl scale-110 opacity-60" />
            <img src={posterUrl} alt={event.title} className="relative w-full h-full object-contain" />
            <span className="absolute bottom-3 right-3 inline-flex items-center gap-1.5 rounded-full bg-bg-card px-3 py-1.5 font-body text-sm text-text-primary group-hover:text-tomate transition-colors">
              <Maximize2 size={14} aria-hidden="true" /> Ver el afiche completo
            </span>
          </a>
        )}

        {/* Header */}
        <div className="flex flex-wrap items-start gap-3 mb-4">
          <Badge variant="tomate">{typeLabel}</Badge>
          {!event.is_published && <Badge variant="secondary">Borrador</Badge>}
        </div>
        <h1 className="font-display font-bold text-text-primary text-[36px] leading-tight mb-6">
          {event.title}
        </h1>

        {isOrganizer && (
          <div className="mb-8 flex flex-wrap items-center gap-3 rounded-card border border-border bg-bg-card p-4">
            <p className="font-body text-sm text-text-muted flex-1 min-w-[12rem]">
              {event.is_published
                ? 'Este evento es tuyo. Ya está publicado: puedes borrarlo, pero ya no editarlo.'
                : 'Este evento es tuyo y está en revisión. Puedes editarlo o borrarlo.'}
            </p>
            {!event.is_published && (
              <Button asChild variant="primary" size="sm" className="gap-1.5">
                <Link to={ROUTES.DASHBOARD.EVENT_EDIT(event.id)} className="no-underline">
                  <Pencil size={14} aria-hidden /> Editar
                </Link>
              </Button>
            )}
            <Button variant="outline" size="sm" className="gap-1.5" onClick={() => setConfirmDelete(true)}>
              <Trash2 size={14} aria-hidden /> Borrar evento
            </Button>
          </div>
        )}

        <div className="grid grid-cols-1 md:grid-cols-3 gap-8">
          {/* Descripción */}
          <div className="md:col-span-2 space-y-6">
            {event.description && (
              <p className="font-body text-text-primary leading-relaxed">{event.description}</p>
            )}

            {event.is_published &&
              (hasEnded ? (
                <p className="font-body text-sm text-text-muted">Este evento ya terminó.</p>
              ) : !isAuthenticated ? (
                <Button asChild variant="primary" className="gap-2">
                  <Link to={ROUTES.LOGIN} state={{ from: location.pathname }} className="no-underline">
                    <UserPlus size={16} />
                    Inicia sesión para inscribirte
                  </Link>
                </Button>
              ) : event.is_registered ? (
                <div className="flex flex-wrap items-center gap-3">
                  <p className="inline-flex items-center gap-2 rounded-tag bg-selva-pale px-3 py-1.5 font-body text-sm font-semibold text-selva">
                    <CalendarCheck size={16} />
                    Ya estás inscrito
                  </p>
                  <Button
                    variant="ghost"
                    size="sm"
                    className="gap-1.5"
                    onClick={() => unregisterMutation.mutate()}
                    disabled={busy}
                  >
                    <UserMinus size={14} />
                    {unregisterMutation.isPending ? 'Cancelando…' : 'Cancelar inscripción'}
                  </Button>
                </div>
              ) : (
                <Button
                  variant="primary"
                  className="gap-2"
                  onClick={() => registerMutation.mutate()}
                  disabled={busy}
                >
                  <UserPlus size={16} />
                  {registerMutation.isPending ? 'Inscribiendo…' : 'Inscribirme en este evento'}
                </Button>
              ))}

            {ticketUrl && (
              <Button asChild variant="gold" className="gap-2">
                <a href={ticketUrl} target="_blank" rel="noopener noreferrer" className="no-underline">
                  <Ticket size={16} aria-hidden />
                  Comprar entradas
                </a>
              </Button>
            )}
          </div>

          {/* Detalles */}
          <div className="space-y-4">
            <div className="rounded-card border border-border bg-bg-card p-5 space-y-4">
              <div className="flex items-start gap-3">
                <Calendar size={18} className="text-tomate flex-none mt-0.5" />
                <div>
                  <p className="font-body font-semibold text-text-primary text-sm">
                    {format(startDate, "d 'de' MMMM yyyy", { locale: es })}
                  </p>
                  <p className="font-body text-naranja font-semibold text-xs">
                    {format(startDate, 'HH:mm')} – {format(endDate, 'HH:mm')}
                  </p>
                </div>
              </div>

              {event.location && (
                <div className="flex items-start gap-3">
                  <MapPin size={18} className="text-tomate flex-none mt-0.5" />
                  <div>
                    <p className="font-body text-text-primary text-sm">{event.location}</p>
                    {event.latitude && event.longitude && (
                      <a
                        href={`https://www.google.com/maps?q=${event.latitude},${event.longitude}`}
                        target="_blank"
                        rel="noopener noreferrer"
                        className="font-body text-xs font-semibold text-tomate hover:underline"
                      >
                        Ver en el mapa →
                      </a>
                    )}
                  </div>
                </div>
              )}

              {event.organizer && (
                <div className="border-t border-border pt-4">
                  <p className="font-body text-[11px] uppercase tracking-widest text-text-muted mb-1">
                    Organizador
                  </p>
                  <p className="font-body text-sm text-text-primary">
                    {event.organizer.first_name} {event.organizer.last_name}
                  </p>
                </div>
              )}
            </div>
          </div>
        </div>
      </div>
      <ConfirmDialog
        open={confirmDelete}
        title="¿Borrar este evento?"
        description="Se quita del calendario y las personas inscritas dejan de verlo. Esto no se puede deshacer."
        confirmLabel="Sí, borrar"
        cancelLabel="Mantenerlo"
        tone="danger"
        isPending={deleteMutation.isPending}
        onConfirm={() => deleteMutation.mutate()}
        onCancel={() => setConfirmDelete(false)}
      />
    </div>
  )
}
