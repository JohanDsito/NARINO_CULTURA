import { Suspense, lazy, useMemo, useState } from 'react'
import { keepPreviousData, useQuery } from '@tanstack/react-query'
import { format, startOfMonth, endOfMonth } from 'date-fns'
import { es } from 'date-fns/locale'
import { Calendar } from '@/components/ui/calendar'
import { PageLoader } from '@/components/layout/page-loader'
import { eventsApi, normalizeEventsResponse } from '@/api/events.api'
import { Card, CardContent, CardHeader, CardTitle } from '@/components/ui/card'
import { Badge } from '@/components/ui/badge'
import { FotoCompleta } from '@/components/ui/foto-completa'
import { optimizeImage } from '@/utils/cloudinary'
import { Button } from '@/components/ui/button'
import { useAuthStore } from '@/store/authStore'
import { eventType } from '@/constants/labels'

// El formulario (react-hook-form + zod) solo lo usa el administrador: no se descarga en la portada de los demás
const EventFormModal = lazy(() =>
  import('./event-form-modal').then((m) => ({ default: m.EventFormModal })),
)

interface EventCalendarProps {
  showCreateButton?: boolean
  /** `false` cuando la página ya tiene su propio título de eventos (la agenda): así no se repite. */
  conEncabezado?: boolean
}

export function EventCalendar({ showCreateButton = false, conEncabezado = true }: EventCalendarProps) {
  // Con su encabezado (h2 «Eventos», en la portada) los títulos del mes y del día son h3. Sin él, la página ya tiene el
  // h1 «Eventos» justo encima y suben a h2 para no saltar un nivel (lo marcó el validador del W3C en /events).
  const nivelTitulos = conEncabezado ? 3 : 2
  const TituloDia = conEncabezado ? 'h3' : 'h2'
  const [selectedDate, setSelectedDate] = useState<Date>(new Date())
  const [visibleMonth, setVisibleMonth] = useState<Date>(new Date())
  const [showEventForm, setShowEventForm] = useState(false)
  // El formulario se descarga en el primer clic y después queda montado: al cerrarlo con "Cancelar" o la X
  // no se pierde lo que se había escrito (EventFormModal devuelve null mientras está cerrado).
  const [eventFormLoaded, setEventFormLoaded] = useState(false)
  const { user } = useAuthStore()
  const isAdmin = user?.role === 'admin' || user?.role === 'cultural_manager'

  const monthStart = format(startOfMonth(visibleMonth), 'yyyy-MM-dd')
  const monthEnd = format(endOfMonth(visibleMonth), 'yyyy-MM-dd')

  const {
    data: events = [],
    isFetching,
    isLoading,
    isError,
    refetch,
  } = useQuery({
    queryKey: ['events', monthStart, monthEnd],
    queryFn: () =>
      eventsApi
        .getEventsByDateRange(monthStart, monthEnd)
        .then((res) => normalizeEventsResponse(res.data)),
    placeholderData: keepPreviousData,
    staleTime: 5 * 60 * 1000,
  })

  const selectedDateStr = format(selectedDate, 'yyyy-MM-dd')
  const selectedDayEvents = useMemo(
    () =>
      events
        .filter(
          (event) =>
            format(new Date(event.start_date), 'yyyy-MM-dd') === selectedDateStr
        )
        .sort(
          (a, b) =>
            new Date(a.start_date).getTime() - new Date(b.start_date).getTime()
        ),
    [events, selectedDateStr]
  )

  if (isLoading && events.length === 0) {
    return <PageLoader label="Cargando eventos..." />
  }

  const handleSelectDate = (date: Date) => {
    setSelectedDate(date)
    setVisibleMonth(date)
  }

  const handleMonthChange = (date: Date) => {
    setVisibleMonth(date)
    setSelectedDate(date)
  }

  return (
    <div className="space-y-6">
      <div className="flex flex-col gap-3 sm:flex-row sm:items-center sm:justify-between">
        {conEncabezado && (
          <div>
            <p className="nc-eyebrow text-tomate">Agenda cultural</p>
            <h2 className="text-2xl font-extrabold text-text-primary">Eventos</h2>
          </div>
        )}
        {isAdmin && showCreateButton && (
          <Button
            onClick={() => {
              setEventFormLoaded(true)
              setShowEventForm(true)
            }}
          >
            + Agregar evento
          </Button>
        )}
      </div>

      {isAdmin && showCreateButton && eventFormLoaded && (
        <Suspense fallback={null}>
          <EventFormModal
            open={showEventForm}
            onOpenChange={setShowEventForm}
            onSuccess={() => {
              setShowEventForm(false)
              refetch()
            }}
          />
        </Suspense>
      )}

      {isError && (
        <Card className="border-error/40">
          <CardContent className="pt-6">
            <p className="text-center text-sm text-error">
              No se pudieron cargar los eventos. Intenta de nuevo más tarde.
            </p>
          </CardContent>
        </Card>
      )}

      {/* El calendario no pasa de 30rem: más ancho, los días quedaban sueltos en la fila */}
      <div className="grid gap-6 lg:grid-cols-[minmax(0,30rem)_1fr]">
        <div>
          <Calendar
            events={events}
            currentMonth={visibleMonth}
            isLoading={isFetching}
            selectedDate={selectedDate}
            onMonthChange={handleMonthChange}
            onSelectDate={handleSelectDate}
            nivelTitulo={nivelTitulos}
          />
        </div>

        <div className="space-y-4">
          <div>
            <TituloDia className="text-lg font-semibold mb-4">
              Eventos: {format(selectedDate, 'd \'de\' MMMM', { locale: es })}
            </TituloDia>

            {selectedDayEvents.length === 0 ? (
              <Card>
                <CardContent className="pt-6">
                  <p className="text-center text-text-secondary">
                    No hay eventos para este día
                  </p>
                </CardContent>
              </Card>
            ) : (
              <div className="space-y-3">
                {selectedDayEvents.map((event) => {
                  const { label: eventTypeLabel, className: eventTypeStyle } = eventType(event.event_type)

                  return (
                    <Card
                      key={event.id}
                      className="overflow-hidden transition-shadow hover:shadow-md"
                    >
                      {event.image_url && (
                        // El afiche completo: los verticales no pierden la parte de arriba ni la de abajo
                        <div className="aspect-[4/3] w-full overflow-hidden">
                          <FotoCompleta
                            src={optimizeImage(event.image_url, 900)}
                            fondoSrc={optimizeImage(event.image_url, 64)}
                            alt={event.title}
                            loading="lazy"
                          />
                        </div>
                      )}

                      <CardHeader className="pb-3">
                        <div className="flex items-start justify-between gap-2">
                          <CardTitle className="text-base line-clamp-2">
                            {event.title}
                          </CardTitle>
                          <Badge
                            className={`flex-shrink-0 ${eventTypeStyle}`}
                          >
                            {eventTypeLabel}
                          </Badge>
                        </div>
                      </CardHeader>

                      <CardContent className="space-y-3">
                        {event.description && (
                          <p className="text-sm text-text-secondary line-clamp-2">
                            {event.description}
                          </p>
                        )}

                        {event.location && (
                          <div className="text-sm">
                            <p className="font-medium">Ubicación:</p>
                            <p className="text-text-secondary">
                              {event.location}
                            </p>
                          </div>
                        )}

                        <div className="text-sm">
                          <p className="font-medium">Horario:</p>
                          <p className="text-text-secondary">
                            {format(new Date(event.start_date), 'HH:mm')} -{' '}
                            {format(new Date(event.end_date), 'HH:mm')}
                          </p>
                        </div>

                        {event.organizer && (
                          <div className="text-sm border-t pt-3">
                            <p className="font-medium">Organizador:</p>
                            <p className="text-text-secondary">
                              {event.organizer.first_name}{' '}
                              {event.organizer.last_name}
                            </p>
                          </div>
                        )}
                      </CardContent>
                    </Card>
                  )
                })}
              </div>
            )}
          </div>
        </div>
      </div>
    </div>
  )
}
