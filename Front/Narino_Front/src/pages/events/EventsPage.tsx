import { useState } from 'react'

import { useAuthStore } from '@/store/authStore'
import { EventCalendar, EventsList } from '@/components/events'
import { cn } from '@/utils'

type View = 'calendar' | 'list'

const VIEWS: { value: View; label: string }[] = [
  { value: 'calendar', label: 'Calendario' },
  { value: 'list', label: 'Lista' },
]

export default function EventsPage() {
  const user = useAuthStore((s) => s.user)
  const canCreate = user?.role === 'admin' || user?.role === 'cultural_manager'
  // Igual que la app: la agenda se ve como calendario o como lista
  const [view, setView] = useState<View>('calendar')

  return (
    <div className="min-h-screen pt-16">
      <div className="mx-auto max-w-6xl px-6 py-8">
        {/* Título de la página: es el mismo en las dos vistas (el calendario no repite el suyo) */}
        <p className="nc-eyebrow text-tomate">Agenda cultural</p>
        <h1 className="mb-6 text-2xl font-extrabold text-text-primary">Eventos</h1>
        <div role="group" aria-label="Ver la agenda como" className="mb-6 inline-flex rounded-input border border-border p-1">
          {VIEWS.map((v) => (
            <button
              key={v.value}
              type="button"
              aria-pressed={view === v.value}
              onClick={() => setView(v.value)}
              className={cn(
                'rounded-input px-4 py-1.5 font-body text-sm font-semibold transition-colors',
                view === v.value ? 'bg-tomate-fill text-on-tomate' : 'text-text-muted hover:text-text-primary',
              )}
            >
              {v.label}
            </button>
          ))}
        </div>
        {view === 'calendar' ? <EventCalendar showCreateButton={canCreate} conEncabezado={false} /> : <EventsList />}
      </div>
    </div>
  )
}
