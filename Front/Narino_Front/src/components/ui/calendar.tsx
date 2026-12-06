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
import { cn } from '@/utils'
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

  const dayNames = ['Dom', 'Lun', 'Mar', 'Mié', 'Jue', 'Vie', 'Sáb']
  const hoy = new Date()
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
    <div className="nc-card w-full rounded-card border border-border bg-bg-card px-3 pb-4 pt-3 sm:px-6 sm:pb-6 sm:pt-5">
      {/* Header */}
      <div className="mb-3 flex items-center justify-between pl-2 sm:mb-4">
        <div>
          <TituloMes id={idTitulo} className="font-display text-xl font-semibold capitalize text-text-primary">
            {format(currentMonth, 'MMMM yyyy', { locale: es })}
          </TituloMes>
          {isLoading && (
            <p className="mt-1 text-xs text-text-secondary">
              Actualizando eventos...
            </p>
          )}
        </div>
        <div className="flex gap-1">
          <Button
            type="button"
            variant="ghost"
            size="icon"
            onClick={handlePrevMonth}
            aria-label="Mes anterior"
          >
            <ChevronLeft className="h-5 w-5" />
          </Button>
          <Button
            type="button"
            variant="ghost"
            size="icon"
            onClick={handleNextMonth}
            aria-label="Mes siguiente"
          >
            <ChevronRight className="h-5 w-5" />
          </Button>
        </div>
      </div>

      {/* RNF09 (WCAG 2.1.1): rejilla de WAI-ARIA. Cada día es un botón; solo uno está en el orden de tabulación y las
          flechas se mueven entre días (Inicio/Fin: la semana; RePág/AvPág: el mes). */}
      <div role="grid" aria-labelledby={idTitulo} className="space-y-1" onKeyDown={alTeclear}>
        <div role="row" className="grid grid-cols-7">
          {dayNames.map((day) => (
            <div key={day} role="columnheader" className="pb-1 text-center text-[12.5px] font-semibold text-text-secondary">
              {day}
            </div>
          ))}
        </div>
        {semanas.map((semana) => (
          <div key={format(semana[0], 'yyyy-MM-dd')} role="row" className="grid grid-cols-7">
            {semana.map((day) => {
              const dateStr = format(day, 'yyyy-MM-dd')
              const dayEvents = eventsByDate.get(dateStr) || []
              const isCurrentMonth = isSameMonth(day, currentMonth)
              const isSelected = Boolean(selectedDate && isSameDay(day, selectedDate))

              const isToday = isSameDay(day, hoy)
              const conEventos = dayEvents.length > 0
              const nombreEventos = conEventos
                ? `, ${dayEvents.length} ${dayEvents.length === 1 ? 'evento' : 'eventos'}: ${dayEvents.map((e) => e.title).join(', ')}`
                : ''

              // Como en la app (5-dic): el número en un círculo en el centro del día, el elegido en azul y un punto
              // naranja si hay eventos. Los nombres de los eventos van en la lista de al lado, no apretados en el día.
              return (
                <div key={dateStr} role="gridcell" aria-selected={isSelected} className="flex justify-center">
                  <button
                    type="button"
                    data-dia={dateStr}
                    tabIndex={isSameDay(day, foco) ? 0 : -1}
                    title={conEventos ? dayEvents.map((e) => e.title).join(' · ') : undefined}
                    onClick={() => {
                      setFoco(day)
                      onSelectDate?.(day)
                    }}
                    className={cn(
                      'relative flex h-11 w-11 items-center justify-center rounded-full text-[15px] tabular-nums transition-colors',
                      'focus-visible:outline-none focus-visible:ring-2 focus-visible:ring-azul focus-visible:ring-offset-2 focus-visible:ring-offset-bg-card',
                      isSelected
                        ? 'bg-azul-fill font-bold text-on-azul shadow-[0_0_14px_rgba(0,229,255,0.35)]'
                        : 'hover:bg-azul-tint',
                      !isSelected && isToday && 'font-bold ring-[1.5px] ring-inset ring-azul/60',
                      !isSelected && !isToday && 'font-medium',
                      !isCurrentMonth && !isSelected && 'text-text-muted opacity-60',
                      isCurrentMonth && !isSelected && 'text-text-primary',
                    )}
                  >
                    <span aria-hidden="true">{format(day, 'd')}</span>
                    <span className="sr-only">
                      {format(day, "d 'de' MMMM 'de' yyyy", { locale: es })}
                      {isToday ? ', hoy' : ''}
                      {nombreEventos}
                    </span>
                    {conEventos ? (
                      <span
                        aria-hidden="true"
                        className={cn('absolute bottom-1 h-[5px] w-[5px] rounded-full', isSelected ? 'bg-on-azul' : 'bg-naranja-fill')}
                      />
                    ) : null}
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
