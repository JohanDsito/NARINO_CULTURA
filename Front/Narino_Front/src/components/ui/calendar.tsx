import { useState, useMemo } from 'react'
import { ChevronLeft, ChevronRight } from 'lucide-react'
import { 
  startOfMonth, 
  endOfMonth, 
  startOfWeek, 
  endOfWeek,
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

  return (
    <div className="nc-card w-full bg-bg-card rounded-card border border-border p-6">
      {/* Header */}
      <div className="flex items-center justify-between mb-6">
        <div>
          <TituloMes className="text-lg font-semibold capitalize">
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

      {/* Days of week */}
      <div className="grid grid-cols-7 gap-2 mb-2">
        {dayNames.map((day) => (
          <div
            key={day}
            className="text-center text-sm font-semibold text-text-secondary py-2"
          >
            {day}
          </div>
        ))}
      </div>

      {/* Calendar grid */}
      <div className="grid grid-cols-7 gap-2">
        {days.map((day) => {
          const dateStr = format(day, 'yyyy-MM-dd')
          const dayEvents = eventsByDate.get(dateStr) || []
          const isCurrentMonth = isSameMonth(day, currentMonth)
          const isSelected = selectedDate && isSameDay(day, selectedDate)

          return (
            <div
              key={dateStr}
              onClick={() => onSelectDate?.(day)}
              className={`
                min-h-[80px] p-2 rounded-[14px] border cursor-pointer transition-colors
                ${!isCurrentMonth ? 'bg-transparent text-text-muted' : 'bg-bg-subtle/70'}
                ${isSelected ? 'border-azul bg-azul-tint' : 'border-border hover:border-azul/50'}
              `}
            >
              <div className="text-sm font-medium mb-1">
                {format(day, 'd')}
              </div>
              <div className="space-y-1">
                {dayEvents.slice(0, 2).map((event) => (
                  <div
                    key={event.id}
                    className="text-xs font-semibold px-1.5 py-0.5 rounded-md bg-tomate-tint text-tomate truncate hover:bg-tomate/20"
                    title={event.title}
                  >
                    {event.title}
                  </div>
                ))}
                {dayEvents.length > 2 && (
                  <div className="text-xs text-text-secondary px-1.5">
                    +{dayEvents.length - 2} más
                  </div>
                )}
              </div>
            </div>
          )
        })}
      </div>
    </div>
  )
}
