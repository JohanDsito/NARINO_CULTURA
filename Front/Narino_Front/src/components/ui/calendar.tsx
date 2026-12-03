import { useEffect, useId, useMemo, useRef, useState, type KeyboardEvent } from 'react'
import { ChevronLeft, ChevronRight } from 'lucide-react'
import { 
  startOfMonth, 
  endOfMonth, 
  startOfWeek, 
  endOfWeek,
  addDays,
  addMonths,
  subMonths,
  isSameMonth,
  isSameDay,
  format,
  eachDayOfInterval
} from 'date-fns'
import { es } from 'date-fns/locale'
import { Button } from '@/components/ui/button'
import type { Event } from '@/api/events.api'

interface CalendarProps {
  events: Event[]
  isLoading?: boolean
  onSelectDate?: (date: Date) => void
  selectedDate?: Date
  currentMonth?: Date
  onMonthChange?: (date: Date) => void
  /**
   * Nivel del título del mes. Por defecto h3, debajo del h2 de su sección; si el calendario va justo bajo el h1 de la
   * página, usa 2 para no saltar niveles de título (WCAG 1.3.1).
   */
  nivelTitulo?: 2 | 3
}

export function Calendar({
  events,
  isLoading = false,
  onMonthChange,
  onSelectDate,
  selectedDate,
  currentMonth: controlledMonth,
  nivelTitulo = 3,
}: CalendarProps) {
  const TituloMes = nivelTitulo === 2 ? 'h2' : 'h3'
  const [uncontrolledMonth, setUncontrolledMonth] = useState(new Date())
  const currentMonth = controlledMonth ?? uncontrolledMonth

  const changeMonth = (date: Date) => {
    if (!controlledMonth) {
      setUncontrolledMonth(date)
    }
    onMonthChange?.(date)
  }

  // Crear un mapa de eventos por fecha
  const eventsByDate = useMemo(() => {
    const map = new Map<string, Event[]>()
    events.forEach((event) => {
      const date = format(new Date(event.start_date), 'yyyy-MM-dd')
      if (!map.has(date)) {
        map.set(date, [])
      }
      map.get(date)!.push(event)
    })
    return map
  }, [events])

  // Obtener todos los días del mes a mostrar
  const monthStart = startOfMonth(currentMonth)
  const monthEnd = endOfMonth(currentMonth)
  const startDate = startOfWeek(monthStart)
  const endDate = endOfWeek(monthEnd)

  const days = eachDayOfInterval({ start: startDate, end: endDate })

  const handlePrevMonth = () => {
    changeMonth(subMonths(currentMonth, 1))
  }

  const handleNextMonth = () => {
    changeMonth(addMonths(currentMonth, 1))
  }

  const dayNames = ['Dom', 'Lun', 'Mar', 'Mié', 'Jue', 'Vie', 'Sab']
  const semanas = Array.from({ length: days.length / 7 }, (_, i) => days.slice(i * 7, i * 7 + 7))

  // El día que recibe el foco con Tab: el elegido si está en el mes, si no hoy, si no el primero del mes
  const idTitulo = useId()
  const [focoPropio, setFoco] = useState<Date | null>(null)
  const enMes = (d?: Date | null) => (d && isSameMonth(d, currentMonth) ? d : null)
  const foco = enMes(focoPropio) ?? enMes(selectedDate) ?? enMes(new Date()) ?? monthStart
  const moverFoco = useRef(false)

  useEffect(() => {
    if (!moverFoco.current) return
    moverFoco.current = false
    document.querySelector<HTMLButtonElement>(`[data-dia="${format(foco, 'yyyy-MM-dd')}"]`)?.focus()
  }, [foco])

  const alTeclear = (e: KeyboardEvent<HTMLDivElement>) => {
    const pasos: Record<string, (d: Date) => Date> = {
      ArrowRight: (d) => addDays(d, 1),
      ArrowLeft: (d) => addDays(d, -1),
      ArrowDown: (d) => addDays(d, 7),
      ArrowUp: (d) => addDays(d, -7),
      Home: (d) => startOfWeek(d),
      End: (d) => endOfWeek(d),
      PageDown: (d) => addMonths(d, 1),
      PageUp: (d) => subMonths(d, 1),
    }
    const paso = pasos[e.key]
    if (!paso) return
    e.preventDefault()
    const destino = paso(foco)
    moverFoco.current = true
    setFoco(destino)
    // Avisa con el día al que se llegó: la página de eventos elige ese día al cambiar de mes
    if (!isSameMonth(destino, currentMonth)) changeMonth(destino)
  }

  return (
    <div className="nc-card w-full bg-bg-card rounded-card border border-border p-6">
      {/* Header */}
      <div className="flex items-center justify-between mb-6">
        <div>
          <TituloMes id={idTitulo} className="text-lg font-semibold capitalize">
            {format(currentMonth, 'MMMM yyyy', { locale: es })}
          </TituloMes>
          {isLoading && (
            <p className="mt-1 text-xs text-text-secondary">
              Actualizando eventos...
            </p>
          )}
        </div>
        <div className="flex gap-2">
          <Button
            type="button"
            variant="outline"
            size="icon"
            onClick={handlePrevMonth}
            aria-label="Mes anterior"
          >
            <ChevronLeft className="h-4 w-4" />
          </Button>
          <Button
            type="button"
            variant="outline"
            size="icon"
            onClick={handleNextMonth}
            aria-label="Mes siguiente"
          >
            <ChevronRight className="h-4 w-4" />
          </Button>
        </div>
      </div>

      {/* RNF09 (WCAG 2.1.1): rejilla de WAI-ARIA. Cada día es un botón; solo uno está en el orden de tabulación y las
          flechas se mueven entre días (Inicio/Fin: la semana; RePág/AvPág: el mes). */}
      <div role="grid" aria-labelledby={idTitulo} className="space-y-2" onKeyDown={alTeclear}>
        <div role="row" className="grid grid-cols-7 gap-2">
          {dayNames.map((day) => (
            <div key={day} role="columnheader" className="text-center text-sm font-semibold text-text-secondary py-2">
              {day}
            </div>
          ))}
        </div>
        {semanas.map((semana) => (
          <div key={format(semana[0], 'yyyy-MM-dd')} role="row" className="grid grid-cols-7 gap-2">
            {semana.map((day) => {
              const dateStr = format(day, 'yyyy-MM-dd')
              const dayEvents = eventsByDate.get(dateStr) || []
              const isCurrentMonth = isSameMonth(day, currentMonth)
              const isSelected = Boolean(selectedDate && isSameDay(day, selectedDate))

              return (
                <div key={dateStr} role="gridcell" aria-selected={isSelected}>
                  <button
                    type="button"
                    data-dia={dateStr}
                    tabIndex={isSameDay(day, foco) ? 0 : -1}
                    onClick={() => {
                      setFoco(day)
                      onSelectDate?.(day)
                    }}
                    className={`
                      block w-full text-left min-h-[80px] p-2 rounded-[14px] border cursor-pointer transition-colors
                      focus-visible:outline-none focus-visible:ring-2 focus-visible:ring-azul
                      ${!isCurrentMonth ? 'bg-transparent text-text-muted' : 'bg-bg-subtle/70'}
                      ${isSelected ? 'border-azul bg-azul-tint' : 'border-border hover:border-azul/50'}
                    `}
                  >
                    <span className="block text-sm font-medium mb-1">
                      <span aria-hidden="true">{format(day, 'd')}</span>
                      <span className="sr-only">{format(day, "d 'de' MMMM 'de' yyyy", { locale: es })}</span>
                    </span>
                    <span className="block space-y-1">
                      {dayEvents.slice(0, 2).map((event) => (
                        // El tinte es translúcido: sobre el fondo gris del día el texto tomate bajaba a 4,44:1 (axe,
                        // WCAG 1.4.3). Con la base de tarjeta debajo queda en 4,99:1 en claro, sea cual sea el día.
                        <span key={event.id} className="block rounded-md bg-bg-card" title={event.title}>
                          <span className="block text-xs font-semibold px-1.5 py-0.5 rounded-md bg-tomate-tint text-tomate truncate">
                            {event.title}
                          </span>
                        </span>
                      ))}
                      {dayEvents.length > 2 && (
                        <span className="block text-xs text-text-secondary px-1.5">
                          +{dayEvents.length - 2} más
                        </span>
                      )}
                    </span>
                  </button>
                </div>
              )
            })}
          </div>
        ))}
      </div>
    </div>
  )
}
