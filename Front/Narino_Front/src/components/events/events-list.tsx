import { useState } from 'react'
import { useQuery } from '@tanstack/react-query'
import { Link } from 'react-router-dom'
import { addDays, format, isSameDay, startOfDay } from 'date-fns'
import { es } from 'date-fns/locale'
import { CalendarDays, MapPin } from 'lucide-react'

import { eventsApi, normalizeEventsResponse, type Event } from '@/api/events.api'
import { Badge } from '@/components/ui/badge'
import { Button } from '@/components/ui/button'
import { EVENT_TYPES } from '@/constants/labels'
import { ROUTES } from '@/constants/routes'

const TYPE_LABEL: Record<string, string> = Object.fromEntries(EVENT_TYPES.map((t) => [t.value, t.label]))

function EventRow({ event }: { event: Event }) {
  return (
    <li>
      <Link
        to={ROUTES.EVENT_DETAIL(event.id)}
        className="flex flex-wrap items-center gap-3 rounded-card border border-border bg-bg-card p-4 no-underline hover:shadow-card transition-shadow"
      >
        <div className="min-w-0 flex-1">
          <p className="truncate font-body font-semibold text-text-primary">{event.title}</p>
          <p className="mt-1 flex flex-wrap items-center gap-x-4 gap-y-1 font-body text-[13px] text-text-muted">
            <span className="inline-flex items-center gap-1">
              <CalendarDays size={14} aria-hidden />
              {format(new Date(event.start_date), "EEEE d 'de' MMMM, HH:mm", { locale: es })}
            </span>
            <span className="inline-flex items-center gap-1">
              <MapPin size={14} aria-hidden />
              {event.location}
            </span>
          </p>
        </div>
        <Badge variant="tomate">{TYPE_LABEL[event.event_type] ?? event.event_type}</Badge>
      </Link>
    </li>
  )
}

function Section({ title, events }: { title: string; events: Event[] }) {
  if (events.length === 0) return null
  return (
    <section aria-label={title} className="space-y-3">
      <h2 className="font-display font-bold text-text-primary text-[18px]">{title}</h2>
      <ul className="space-y-3">
        {events.map((e) => (
          <EventRow key={e.id} event={e} />
        ))}
      </ul>
    </section>
  )
}

/**
 * Agenda en lista, como en la app: próximos eventos en "Hoy", "Esta semana" y "Más adelante", y los pasados
 * solo si se piden (del más reciente al más antiguo). Un evento es pasado cuando ya terminó.
 */
export function EventsList({ now = new Date() }: { now?: Date }) {
  const [showPast, setShowPast] = useState(false)
  const today = startOfDay(now)
  const todayParam = format(today, 'yyyy-MM-dd')

  const upcomingQuery = useQuery({
    queryKey: ['events', 'upcoming', todayParam],
    queryFn: async () => normalizeEventsResponse((await eventsApi.getUpcomingEvents(todayParam)).data),
  })
  const pastQuery = useQuery({
    queryKey: ['events', 'past', todayParam],
    queryFn: async () => normalizeEventsResponse((await eventsApi.getPastEvents(todayParam)).data),
    enabled: showPast,
  })

  const upcoming = (upcomingQuery.data ?? [])
    .filter((e) => new Date(e.end_date) >= now)
    .sort((a, b) => a.start_date.localeCompare(b.start_date))
  const weekEnd = addDays(today, 7)
  const todayEvents = upcoming.filter((e) => isSameDay(new Date(e.start_date), today))
  const weekEvents = upcoming.filter((e) => {
    const d = new Date(e.start_date)
    return !isSameDay(d, today) && d < weekEnd
  })
  const laterEvents = upcoming.filter((e) => new Date(e.start_date) >= weekEnd)
  const past = (pastQuery.data ?? []).filter((e) => new Date(e.end_date) < now)

  if (upcomingQuery.isLoading) return <p className="font-body text-sm text-text-muted">Cargando eventos…</p>
  if (upcomingQuery.isError) {
    return (
      <div className="flex flex-wrap items-center gap-3">
        <p className="font-body text-sm text-text-muted">No pudimos cargar los eventos.</p>
        <Button variant="ghost" size="sm" onClick={() => upcomingQuery.refetch()}>
          Reintentar
        </Button>
      </div>
    )
  }

  return (
    <div className="space-y-8">
      {upcoming.length === 0 ? (
        <div className="py-12 text-center">
          <p className="font-body font-semibold text-text-primary">No hay eventos próximos</p>
          <p className="mt-1 font-body text-sm text-text-muted">Pronto habrá conciertos, ferias y talleres en la agenda.</p>
        </div>
      ) : (
        <>
          <Section title="Hoy" events={todayEvents} />
          <Section title="Esta semana" events={weekEvents} />
          <Section title="Más adelante" events={laterEvents} />
        </>
      )}

      <div className="space-y-4">
        <Button variant="outline" onClick={() => setShowPast((v) => !v)} aria-expanded={showPast}>
          {showPast ? 'Ocultar eventos pasados' : 'Ver eventos pasados'}
        </Button>
        {showPast &&
          (pastQuery.isLoading ? (
            <p className="font-body text-sm text-text-muted">Cargando eventos pasados…</p>
          ) : pastQuery.isError ? (
            <p className="font-body text-sm text-text-muted">No pudimos cargar los eventos pasados.</p>
          ) : past.length === 0 ? (
            <p className="font-body text-sm text-text-muted">No hay eventos pasados.</p>
          ) : (
            <Section title="Eventos pasados" events={past} />
          ))}
      </div>
    </div>
  )
}
