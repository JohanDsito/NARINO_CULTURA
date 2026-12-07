import { describe, it, expect, vi, beforeEach, afterEach } from 'vitest'
import { act, fireEvent, screen } from '@testing-library/react'

import { eventsApi, type Event } from '@/api/events.api'
import { INTERVALO_MS, afichesVigentes } from '@/components/home/afiches'
import { CarruselAfiches } from '@/components/home/carrusel-afiches'
import { renderWithProviders } from '@/test/render'

vi.mock('@/api/events.api', async () => {
  const actual = await vi.importActual<typeof import('@/api/events.api')>('@/api/events.api')
  return { ...actual, eventsApi: { getUpcomingEvents: vi.fn() } }
})

const mockedUpcoming = vi.mocked(eventsApi.getUpcomingEvents)

function ev(id: string, start: string, end: string, overrides: Partial<Event> = {}): Event {
  return {
    id,
    title: `Evento ${id}`,
    description: '',
    event_type: 'TALLER',
    start_date: start,
    end_date: end,
    location: 'Pasto',
    image_url: `https://cdn.test/${id}.jpg`,
    is_published: true,
    organizer: { id: 'u1', first_name: 'Olga', last_name: 'Paz' },
    created_at: '',
    updated_at: '',
    ...overrides,
  }
}

function responder(eventos: Event[]) {
  mockedUpcoming.mockResolvedValue({ data: eventos } as Awaited<ReturnType<typeof eventsApi.getUpcomingEvents>>)
}

function reducirMovimiento(reducir: boolean) {
  vi.mocked(window.matchMedia).mockImplementation(
    (query: string) => ({ matches: reducir && query.includes('reduced-motion'), media: query }) as MediaQueryList,
  )
}

const AHORA = new Date('2026-12-07T12:00:00-05:00')

describe('afichesVigentes', () => {
  it('deja los que tienen afiche y no han terminado, del más próximo al más lejano, hasta ocho', () => {
    const eventos = [
      ev('tarde', '2026-12-20T18:00:00-05:00', '2026-12-20T22:00:00-05:00'),
      ev('sin-afiche', '2026-12-08T18:00:00-05:00', '2026-12-08T22:00:00-05:00', { image_url: '' }),
      ev('terminado', '2026-12-01T18:00:00-05:00', '2026-12-01T22:00:00-05:00'),
      ev('en-curso', '2026-12-01T09:00:00-05:00', '2026-12-22T18:00:00-05:00'),
      ...Array.from({ length: 8 }, (_, i) => ev(`m${i}`, `2027-01-1${i}T10:00:00-05:00`, `2027-01-1${i}T12:00:00-05:00`)),
    ]
    const ids = afichesVigentes(eventos, AHORA).map((e) => e.id)
    expect(ids).toEqual(['en-curso', 'tarde', 'm0', 'm1', 'm2', 'm3', 'm4', 'm5'])
  })
})

describe('CarruselAfiches', () => {
  beforeEach(() => {
    vi.useFakeTimers({ toFake: ['Date', 'setInterval', 'clearInterval'] })
    vi.setSystemTime(AHORA)
    reducirMovimiento(false)
    mockedUpcoming.mockReset()
  })
  afterEach(() => vi.useRealTimers())

  it('pide los eventos desde hace 60 días y, sin afiches vigentes, deja la portada del Carnaval', async () => {
    responder([ev('viejo', '2026-11-01T10:00:00-05:00', '2026-11-01T12:00:00-05:00')])
    renderWithProviders(<CarruselAfiches />)
    expect(screen.getByAltText(/Carnaval de Negros y Blancos/)).toBeInTheDocument()
    await act(async () => {})
    expect(mockedUpcoming).toHaveBeenCalledWith('2026-10-08')
    expect(screen.getByAltText(/Carnaval de Negros y Blancos/)).toBeInTheDocument()
    expect(screen.queryByRole('region')).not.toBeInTheDocument()
  })

  it('con un solo afiche lo muestra completo, con su título, su fecha y el enlace al evento, sin controles', async () => {
    responder([ev('uno', '2026-12-12T19:00:00-05:00', '2026-12-12T22:00:00-05:00', { title: 'Noche de velitas' })])
    renderWithProviders(<CarruselAfiches />)
    const enlace = await screen.findByRole('link', { name: 'Noche de velitas (1 de 1)' })
    expect(enlace).toHaveAttribute('href', '/events/uno')
    expect(screen.getByText('12 de diciembre')).toBeInTheDocument()
    const fotos = enlace.querySelectorAll('img')
    expect(fotos[1]).toHaveAttribute('src', 'https://cdn.test/uno.jpg')
    expect(fotos[1]).toHaveAttribute('loading', 'eager')
    expect(screen.queryByRole('button')).not.toBeInTheDocument()
  })

  it('con varios pasa sola, se mueve con las flechas y los puntos y da la vuelta en los extremos', async () => {
    responder([
      ev('a', '2026-12-10T10:00:00-05:00', '2026-12-10T12:00:00-05:00'),
      ev('b', '2026-12-11T10:00:00-05:00', '2026-12-11T12:00:00-05:00'),
      ev('c', '2026-12-12T10:00:00-05:00', '2026-12-12T12:00:00-05:00'),
    ])
    renderWithProviders(<CarruselAfiches />)
    expect(await screen.findByRole('link', { name: 'Evento a (1 de 3)' })).toBeInTheDocument()
    expect(screen.getByRole('button', { name: 'Ver afiche 1 de 3: Evento a' })).toHaveAttribute('aria-current', 'true')
    expect(screen.getByRole('button', { name: 'Ver afiche 2 de 3: Evento b' })).not.toHaveAttribute('aria-current')
    // Los demás afiches ya están montados (se descargan antes de verse), pero ocultos y fuera del tabulador
    expect(screen.queryByRole('link', { name: 'Evento b (2 de 3)' })).not.toBeInTheDocument()
    const oculto = document.querySelector('a[aria-label="Evento b (2 de 3)"]')
    expect(oculto).toHaveAttribute('aria-hidden', 'true')
    expect(oculto).toHaveAttribute('tabindex', '-1')
    expect(oculto).toHaveClass('opacity-0')

    act(() => vi.advanceTimersByTime(INTERVALO_MS))
    const segundo = screen.getByRole('link', { name: 'Evento b (2 de 3)' })
    expect(segundo.querySelectorAll('img')[1]).toHaveAttribute('loading', 'lazy')

    fireEvent.click(screen.getByRole('button', { name: 'Afiche siguiente' }))
    expect(screen.getByRole('link', { name: 'Evento c (3 de 3)' })).toBeInTheDocument()
    fireEvent.click(screen.getByRole('button', { name: 'Afiche siguiente' }))
    expect(screen.getByRole('link', { name: 'Evento a (1 de 3)' })).toBeInTheDocument()
    fireEvent.click(screen.getByRole('button', { name: 'Afiche anterior' }))
    expect(screen.getByRole('link', { name: 'Evento c (3 de 3)' })).toBeInTheDocument()
    fireEvent.click(screen.getByRole('button', { name: 'Ver afiche 2 de 3: Evento b' }))
    expect(screen.getByRole('link', { name: 'Evento b (2 de 3)' })).toBeInTheDocument()
  })

  it('se detiene con el puntero o el foco encima y sigue al salir', async () => {
    responder([
      ev('a', '2026-12-10T10:00:00-05:00', '2026-12-10T12:00:00-05:00'),
      ev('b', '2026-12-11T10:00:00-05:00', '2026-12-11T12:00:00-05:00'),
    ])
    renderWithProviders(<CarruselAfiches />)
    await screen.findByRole('link', { name: 'Evento a (1 de 2)' })
    const carrusel = screen.getByRole('region', { name: 'Afiches de los próximos eventos' })

    fireEvent.mouseEnter(carrusel)
    act(() => vi.advanceTimersByTime(INTERVALO_MS * 2))
    expect(screen.getByRole('link', { name: 'Evento a (1 de 2)' })).toBeInTheDocument()
    fireEvent.mouseLeave(carrusel)
    act(() => vi.advanceTimersByTime(INTERVALO_MS))
    expect(screen.getByRole('link', { name: 'Evento b (2 de 2)' })).toBeInTheDocument()

    fireEvent.focus(screen.getByRole('button', { name: 'Afiche anterior' }))
    act(() => vi.advanceTimersByTime(INTERVALO_MS * 2))
    expect(screen.getByRole('link', { name: 'Evento b (2 de 2)' })).toBeInTheDocument()
    fireEvent.blur(screen.getByRole('button', { name: 'Afiche anterior' }))
    act(() => vi.advanceTimersByTime(INTERVALO_MS))
    expect(screen.getByRole('link', { name: 'Evento a (1 de 2)' })).toBeInTheDocument()
  })

  it('no pasa solo si la persona pidió menos movimiento', async () => {
    reducirMovimiento(true)
    responder([
      ev('a', '2026-12-10T10:00:00-05:00', '2026-12-10T12:00:00-05:00'),
      ev('b', '2026-12-11T10:00:00-05:00', '2026-12-11T12:00:00-05:00'),
    ])
    renderWithProviders(<CarruselAfiches />)
    await screen.findByRole('link', { name: 'Evento a (1 de 2)' })
    act(() => vi.advanceTimersByTime(INTERVALO_MS * 3))
    expect(screen.getByRole('link', { name: 'Evento a (1 de 2)' })).toBeInTheDocument()
  })
})
