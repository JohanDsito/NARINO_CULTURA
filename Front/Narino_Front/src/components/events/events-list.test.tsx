import { beforeEach, describe, expect, it, vi } from 'vitest'
import { fireEvent, screen, within } from '@testing-library/react'

import { eventsApi, type Event } from '@/api/events.api'
import { EventsList } from '@/components/events/events-list'
import { renderWithProviders } from '@/test/render'
import { getButton, getLink } from '@/test/queries'

vi.mock('@/api/events.api', async (importOriginal) => {
  const real = await importOriginal<typeof import('@/api/events.api')>()
  return { ...real, eventsApi: { getUpcomingEvents: vi.fn(), getPastEvents: vi.fn() } }
})

const api = vi.mocked(eventsApi)

// Miércoles 10 de junio de 2026, 15:00 (hora local)
const NOW = new Date(2026, 5, 10, 15, 0)

function event(id: string, start: Date, hours = 2, extra: Partial<Event> = {}): Event {
  return {
    id,
    title: `Evento ${id}`,
    description: '',
    event_type: 'CONCIERTO',
    start_date: start.toISOString(),
    end_date: new Date(start.getTime() + hours * 3_600_000).toISOString(),
    location: 'Pasto',
    is_published: true,
    organizer: { id: 'o', email: 'o@x.co', first_name: 'O', last_name: 'P' },
    created_at: '',
    updated_at: '',
    ...extra,
  }
}

const renderList = () => renderWithProviders(<EventsList now={NOW} />)

beforeEach(() => {
  vi.clearAllMocks()
  api.getUpcomingEvents.mockResolvedValue({ data: [] } as never)
  api.getPastEvents.mockResolvedValue({ data: [] } as never)
})

describe('EventsList', () => {
  it('pide los próximos desde hoy y los agrupa en Hoy, Esta semana y Más adelante, en orden', async () => {
    api.getUpcomingEvents.mockResolvedValue({
      data: {
        results: [
          event('later', new Date(2026, 5, 20, 19, 0)),
          event('week', new Date(2026, 5, 12, 18, 0), 2, { event_type: 'FERIA' }),
          event('today', new Date(2026, 5, 10, 16, 0)),
          event('ended-today', new Date(2026, 5, 10, 9, 0)),
        ],
      },
    } as never)
    renderList()
    expect(screen.getByText('Cargando eventos…')).toBeInTheDocument()
    const hoy = await screen.findByRole('region', { name: 'Hoy' })
    expect(within(hoy).getByText('Evento today')).toBeInTheDocument()
    // El de esta mañana ya terminó: no es próximo
    expect(screen.queryByText('Evento ended-today')).not.toBeInTheDocument()
    const semana = screen.getByRole('region', { name: 'Esta semana' })
    expect(within(semana).getByText('Evento week')).toBeInTheDocument()
    expect(within(semana).getByText('Feria')).toBeInTheDocument()
    expect(within(screen.getByRole('region', { name: 'Más adelante' })).getByText('Evento later')).toBeInTheDocument()
    expect(getLink('Evento today')).toHaveAttribute('href', '/events/today')
    expect(getLink('Evento today')).toHaveTextContent('miércoles 10 de junio, 16:00')
    expect(api.getUpcomingEvents).toHaveBeenCalledWith('2026-06-10')
  })

  it('ordena del más cercano al más lejano dentro de cada grupo, y un tipo desconocido no tumba la fila', async () => {
    api.getUpcomingEvents.mockResolvedValue({
      data: [
        event('b', new Date(2026, 5, 25, 10, 0), 2, { event_type: 'RARO' as Event['event_type'] }),
        event('a', new Date(2026, 5, 22, 10, 0)),
      ],
    } as never)
    renderList()
    const despues = await screen.findByRole('region', { name: 'Más adelante' })
    const titles = within(despues).getAllByText(/Evento /).map((e) => e.textContent)
    expect(titles).toEqual(['Evento a', 'Evento b'])
    expect(within(despues).getByText('RARO')).toBeInTheDocument()
  })

  it('sin próximos muestra el vacío de la app y no muestra secciones', async () => {
    renderList()
    expect(await screen.findByText('No hay eventos próximos')).toBeInTheDocument()
    expect(screen.getByText('Pronto habrá conciertos, ferias y talleres en la agenda.')).toBeInTheDocument()
    expect(screen.queryByRole('region', { name: 'Hoy' })).not.toBeInTheDocument()
  })

  it('los pasados solo se piden al abrirlos, del más reciente al más antiguo, y se pueden ocultar', async () => {
    api.getPastEvents.mockResolvedValue({
      data: [event('ayer', new Date(2026, 5, 9, 18, 0)), event('mayo', new Date(2026, 4, 2, 18, 0))],
    } as never)
    renderList()
    await screen.findByText('No hay eventos próximos')
    expect(api.getPastEvents).not.toHaveBeenCalled()
    fireEvent.click(getButton('Ver eventos pasados'))
    expect(screen.getByText('Cargando eventos pasados…')).toBeInTheDocument()
    const pasados = await screen.findByRole('region', { name: 'Eventos pasados' })
    expect(within(pasados).getAllByText(/Evento /).map((e) => e.textContent)).toEqual(['Evento ayer', 'Evento mayo'])
    expect(api.getPastEvents).toHaveBeenCalledWith('2026-06-10')
    expect(getButton('Ocultar eventos pasados')).toHaveAttribute('aria-expanded', 'true')
    fireEvent.click(getButton('Ocultar eventos pasados'))
    expect(screen.queryByRole('region', { name: 'Eventos pasados' })).not.toBeInTheDocument()
  })

  it('un evento de hoy que sigue en curso no aparece entre los pasados', async () => {
    api.getPastEvents.mockResolvedValue({ data: [event('en-curso', new Date(2026, 5, 10, 14, 0), 3)] } as never)
    renderList()
    await screen.findByText('No hay eventos próximos')
    fireEvent.click(getButton('Ver eventos pasados'))
    expect(await screen.findByText('No hay eventos pasados.')).toBeInTheDocument()
  })

  it('si los pasados no cargan lo dice', async () => {
    api.getPastEvents.mockRejectedValue(new Error('500'))
    renderList()
    await screen.findByText('No hay eventos próximos')
    fireEvent.click(getButton('Ver eventos pasados'))
    expect(await screen.findByText('No pudimos cargar los eventos pasados.')).toBeInTheDocument()
  })

  it('si los próximos no cargan lo dice y "Reintentar" vuelve a pedir', async () => {
    api.getUpcomingEvents.mockRejectedValueOnce(new Error('500'))
    renderList()
    expect(await screen.findByText('No pudimos cargar los eventos.')).toBeInTheDocument()
    fireEvent.click(getButton('Reintentar'))
    expect(await screen.findByText('No hay eventos próximos')).toBeInTheDocument()
  })

  it('sin fecha usa la de hoy', async () => {
    renderWithProviders(<EventsList />)
    expect(await screen.findByText('No hay eventos próximos')).toBeInTheDocument()
    expect(api.getUpcomingEvents).toHaveBeenCalledWith(expect.stringMatching(/^\d{4}-\d{2}-\d{2}$/))
  })
})
