import { describe, it, expect, beforeEach, vi } from 'vitest'
import { QueryClient, QueryClientProvider } from '@tanstack/react-query'
import { fireEvent, render, screen, waitFor } from '@testing-library/react'
import { MemoryRouter, Route, Routes, useLocation } from 'react-router-dom'
import { toast } from 'sonner'

import { eventsApi, type Event } from '@/api/events.api'
import EventDetailPage from '@/pages/events/EventDetailPage'
import { useAuthStore } from '@/store/authStore'
import type { User } from '@/types'
import { AxiosError, type AxiosResponse } from 'axios'
import { findButton } from '@/test/queries'

vi.mock('@/api/events.api', () => ({
  eventsApi: { getEventById: vi.fn(), registerToEvent: vi.fn(), unregisterFromEvent: vi.fn(), deleteEvent: vi.fn() },
}))
vi.mock('sonner', () => ({ toast: { success: vi.fn(), error: vi.fn() } }))

const api = vi.mocked(eventsApi)
const DAY = 24 * 3600 * 1000

function event(overrides: Partial<Event> = {}): Event {
  return {
    id: 'e1',
    title: 'Concierto andino',
    description: 'Música de los Andes',
    event_type: 'CONCIERTO',
    start_date: new Date(Date.now() + DAY).toISOString(),
    end_date: new Date(Date.now() + DAY + 2 * 3600 * 1000).toISOString(),
    location: 'Teatro Imperial, Pasto',
    is_published: true,
    is_registered: false,
    organizer: { id: 'u1', email: 'gestor@narino.test', first_name: 'Gestor', last_name: 'Cultural' },
    created_at: '',
    updated_at: '',
    ...overrides,
  }
}

function LoginProbe() {
  const location = useLocation()
  return <p>Login (volver a {(location.state as { from?: string } | null)?.from})</p>
}

function renderPage() {
  const queryClient = new QueryClient({ defaultOptions: { queries: { retry: false } } })
  return render(
    <QueryClientProvider client={queryClient}>
      <MemoryRouter initialEntries={['/events/e1']}>
        <Routes>
          <Route path="/events/:id" element={<EventDetailPage />} />
          <Route path="/login" element={<LoginProbe />} />
          <Route path="/events" element={<p>Lista de eventos</p>} />
        </Routes>
      </MemoryRouter>
    </QueryClientProvider>,
  )
}

describe('EventDetailPage', () => {
  beforeEach(() => {
    vi.clearAllMocks()
    useAuthStore.setState({ isAuthenticated: true, accessToken: 't', refreshToken: 'r', user: null })
    api.registerToEvent.mockResolvedValue({} as never)
    api.unregisterFromEvent.mockResolvedValue({} as never)
  })

  it('se inscribe y pasa a mostrar «Ya estás inscrito»', async () => {
    api.getEventById
      .mockResolvedValueOnce({ data: event() } as never)
      .mockResolvedValue({ data: event({ is_registered: true }) } as never)
    renderPage()
    fireEvent.click(await findButton(/inscribirme en este evento/i))
    await waitFor(() => expect(api.registerToEvent).toHaveBeenCalledWith('e1'))
    expect(await screen.findByText('Ya estás inscrito')).toBeInTheDocument()
    expect(toast.success).toHaveBeenCalledWith(expect.stringMatching(/te recordaremos/i))
  })

  it('quien ya está inscrito puede cancelar', async () => {
    api.getEventById
      .mockResolvedValueOnce({ data: event({ is_registered: true }) } as never)
      .mockResolvedValue({ data: event({ is_registered: false }) } as never)
    renderPage()
    fireEvent.click(await findButton(/cancelar inscripción/i))
    await waitFor(() => expect(api.unregisterFromEvent).toHaveBeenCalledWith('e1'))
    expect(await findButton(/inscribirme en este evento/i)).toBeInTheDocument()
  })

  it('muestra el mensaje del servidor si no se puede inscribir', async () => {
    api.getEventById.mockResolvedValue({ data: event() } as never)
    api.registerToEvent.mockRejectedValue({
      isAxiosError: true,
      response: { status: 400, data: { detail: 'El evento ya finalizó.' } },
    })
    renderPage()
    fireEvent.click(await findButton(/inscribirme en este evento/i))
    await waitFor(() => expect(toast.error).toHaveBeenCalledWith('El evento ya finalizó.'))
  })

  it('sin sesión invita a iniciar sesión y luego vuelve al evento', async () => {
    useAuthStore.setState({ isAuthenticated: false, accessToken: null, refreshToken: null })
    api.getEventById.mockResolvedValue({ data: event() } as never)
    renderPage()
    fireEvent.click(await screen.findByRole('link', { name: /inicia sesión para inscribirte/i }))
    expect(await screen.findByText('Login (volver a /events/e1)')).toBeInTheDocument()
  })

  it('un evento terminado ya no permite inscribirse', async () => {
    api.getEventById.mockResolvedValue({
      data: event({
        start_date: new Date(Date.now() - 2 * DAY).toISOString(),
        end_date: new Date(Date.now() - DAY).toISOString(),
      }),
    } as never)
    renderPage()
    expect(await screen.findByText('Este evento ya terminó.')).toBeInTheDocument()
    expect(screen.queryByRole('button', { name: /inscribirme/i })).not.toBeInTheDocument()
  })

  it('con enlace de entradas muestra "Comprar entradas", que abre en otra pestaña sin dar acceso a la página', async () => {
    api.getEventById.mockResolvedValue({ data: event({ ticket_url: 'https://tuboleta.com/x' }) } as never)
    renderPage()
    const link = (await screen.findByText('Comprar entradas')).closest('a')!
    expect(link).toHaveAttribute('href', 'https://tuboleta.com/x')
    expect(link).toHaveAttribute('target', '_blank')
    expect(link).toHaveAttribute('rel', 'noopener noreferrer')
  })

  it.each([
    ['sin enlace', { ticket_url: null }],
    ['con un enlace que no es http(s)', { ticket_url: 'javascript:alert(1)' }],
    [
      'si el evento ya terminó',
      {
        ticket_url: 'https://tuboleta.com/x',
        start_date: new Date(Date.now() - 2 * DAY).toISOString(),
        end_date: new Date(Date.now() - DAY).toISOString(),
      },
    ],
  ])('no muestra "Comprar entradas" %s', async (_caso, overrides) => {
    api.getEventById.mockResolvedValue({ data: event(overrides) } as never)
    renderPage()
    expect(await screen.findByText('Concierto andino')).toBeInTheDocument()
    expect(screen.queryByText('Comprar entradas')).not.toBeInTheDocument()
  })

  describe('quien organiza el evento', () => {
    beforeEach(() => useAuthStore.setState({ user: { id: 'u1' } as User }))

    it('en revisión: puede editarlo o borrarlo', async () => {
      api.getEventById.mockResolvedValue({ data: event({ is_published: false }) } as never)
      renderPage()
      expect(await screen.findByText('Este evento es tuyo y está en revisión. Puedes editarlo o borrarlo.')).toBeInTheDocument()
      expect(screen.getByText('Editar').closest('a')).toHaveAttribute('href', '/dashboard/events/e1/edit')
      expect(await findButton('Borrar evento')).toBeEnabled()
    })

    it('publicado: puede borrarlo pero ya no editarlo', async () => {
      api.getEventById.mockResolvedValue({ data: event() } as never)
      renderPage()
      expect(
        await screen.findByText('Este evento es tuyo. Ya está publicado: puedes borrarlo, pero ya no editarlo.'),
      ).toBeInTheDocument()
      expect(screen.queryByText('Editar')).not.toBeInTheDocument()
    })

    it('"Mantenerlo" cierra la confirmación sin borrar', async () => {
      api.getEventById.mockResolvedValue({ data: event() } as never)
      renderPage()
      fireEvent.click(await findButton('Borrar evento'))
      const dialog = screen.getByRole('alertdialog')
      expect(dialog).toHaveTextContent('¿Borrar este evento?')
      expect(dialog).toHaveTextContent('Se quita del calendario y las personas inscritas dejan de verlo. Esto no se puede deshacer.')
      fireEvent.click(await findButton('Mantenerlo'))
      expect(screen.queryByRole('alertdialog')).not.toBeInTheDocument()
      expect(api.deleteEvent).not.toHaveBeenCalled()
    })

    it('"Sí, borrar" lo borra, avisa y vuelve a la lista', async () => {
      api.getEventById.mockResolvedValue({ data: event() } as never)
      api.deleteEvent.mockResolvedValue({} as never)
      renderPage()
      fireEvent.click(await findButton('Borrar evento'))
      fireEvent.click(await findButton('Sí, borrar'))
      expect(await screen.findByText('Lista de eventos')).toBeInTheDocument()
      expect(api.deleteEvent).toHaveBeenCalledWith('e1')
      expect(toast.success).toHaveBeenCalledWith('Evento borrado.')
    })

    it('si el servidor no deja borrarlo, muestra su mensaje y cierra la confirmación', async () => {
      api.getEventById.mockResolvedValue({ data: event() } as never)
      api.deleteEvent.mockRejectedValue(
        new AxiosError('403', '403', undefined, undefined, {
          status: 403,
          data: { detail: 'No tienes permiso para realizar esta acción.' },
        } as AxiosResponse),
      )
      renderPage()
      fireEvent.click(await findButton('Borrar evento'))
      fireEvent.click(await findButton('Sí, borrar'))
      await waitFor(() => expect(toast.error).toHaveBeenCalledWith('No tienes permiso para realizar esta acción.'))
      expect(screen.queryByRole('alertdialog')).not.toBeInTheDocument()
    })
  })

  it('quien no organiza el evento no ve las acciones', async () => {
    useAuthStore.setState({ user: { id: 'otra' } as User })
    api.getEventById.mockResolvedValue({ data: event({ is_published: false }) } as never)
    renderPage()
    expect(await screen.findByText('Concierto andino')).toBeInTheDocument()
    expect(screen.queryByText('Borrar evento')).not.toBeInTheDocument()
  })
})
