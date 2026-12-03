import { describe, it, expect, vi, beforeEach, afterEach } from 'vitest'
import { fireEvent, screen, waitFor, within } from '@testing-library/react'
import { toast } from 'sonner'

import { approveEvent, getApprovedEvents, getPendingEvents, rejectEvent } from '@/api/admin.api'
import type { Event } from '@/api/events.api'
import AdminEventsPage from '@/pages/admin/AdminEventsPage'
import { renderWithProviders } from '@/test/render'

vi.mock('@/api/admin.api', () => ({
  getPendingEvents: vi.fn(),
  getApprovedEvents: vi.fn(),
  approveEvent: vi.fn(),
  rejectEvent: vi.fn(),
}))
vi.mock('@/components/events', () => ({
  EventCalendar: ({ showCreateButton, conEncabezado }: { showCreateButton: boolean; conEncabezado: boolean }) => (
    <div>
      calendario:{String(showCreateButton)}:{String(conEncabezado)}
    </div>
  ),
}))
vi.mock('sonner', () => ({ toast: { error: vi.fn(), success: vi.fn() } }))

const mockedPending = vi.mocked(getPendingEvents)
const mockedApproved = vi.mocked(getApprovedEvents)
const mockedApprove = vi.mocked(approveEvent)
const mockedReject = vi.mocked(rejectEvent)

function ev(id: string, overrides: Partial<Event> = {}): Event {
  return {
    id,
    title: `Evento ${id}`,
    description: 'Una descripción',
    event_type: 'CONCIERTO',
    start_date: '2026-05-10T10:00:00Z',
    end_date: '2026-05-10T12:00:00Z',
    location: 'Pasto',
    image_url: 'https://img.test/flyer.jpg',
    is_published: false,
    organizer: { id: 'u1', email: 'o@test.com', first_name: 'Olga', last_name: 'Paz' },
    created_at: '',
    updated_at: '',
    ...overrides,
  }
}

describe('AdminEventsPage', () => {
  beforeEach(() => {
    vi.clearAllMocks()
    mockedPending.mockResolvedValue([ev('p1')])
    mockedApproved.mockResolvedValue([ev('a1', { is_published: true })])
  })
  afterEach(() => vi.restoreAllMocks())

/** Cambia de pestaña (Por aprobar, Publicados, Calendario). */
  const pestaña = (nombre: RegExp) => fireEvent.click(screen.getByRole('button', { name: nombre }))
  const enDialogo = async (nombre: string) =>
    fireEvent.click(within(await screen.findByRole('alertdialog')).getByRole('button', { name: nombre }))

  it('por aprobar muestra flyer, tipo, lugar, organizador y descripción; las pestañas llevan su contador', async () => {
    renderWithProviders(<AdminEventsPage />)
    expect(await screen.findByText('Evento p1')).toBeInTheDocument()
    expect(screen.getByText('Por: Olga Paz')).toBeInTheDocument()
    expect(screen.getByText('Una descripción')).toBeInTheDocument()
    expect(screen.getByText('Concierto')).toBeInTheDocument()
    expect(screen.getByAltText('Evento p1')).toBeInTheDocument()
    await waitFor(() => expect(screen.getByRole('button', { name: /Publicados\s*1/ })).toBeInTheDocument())
    expect(screen.getByRole('button', { name: /Por aprobar\s*1/ })).toHaveAttribute('aria-pressed', 'true')
    // Solo se ve la pestaña elegida
    expect(screen.queryByText('Evento a1')).not.toBeInTheDocument()
  })

  it('publicados muestra cada evento con su organizador; el calendario va sin su título repetido y ofrece crear', async () => {
    renderWithProviders(<AdminEventsPage />)
    await screen.findByText('Evento p1')
    pestaña(/Publicados/)
    expect(await screen.findByText('Evento a1')).toBeInTheDocument()
    expect(screen.getByText('Por: Olga Paz')).toBeInTheDocument()
    expect(screen.queryByText('Evento p1')).not.toBeInTheDocument()
    pestaña(/Calendario/)
    expect(screen.getByText('calendario:true:false')).toBeInTheDocument()
  })

  it('tolera eventos sin imagen, sin fecha, sin descripción, sin nombre de organizador y de tipo desconocido', async () => {
    mockedPending.mockResolvedValue([
      ev('p2', {
        image_url: undefined,
        start_date: '',
        description: '',
        event_type: 'RARO' as Event['event_type'],
        organizer: { id: 'u2', email: 'x@test.com', first_name: '', last_name: '' },
      }),
    ])
    renderWithProviders(<AdminEventsPage />)
    expect(await screen.findByText('Evento p2')).toBeInTheDocument()
    expect(screen.queryByAltText('Evento p2')).not.toBeInTheDocument()
    expect(screen.getByText('Otro')).toBeInTheDocument()
    expect(screen.getByText('—')).toBeInTheDocument()
    expect(screen.getByText('Por:')).toBeInTheDocument()
  })

  it('aprueba un evento pendiente', async () => {
    mockedApprove.mockResolvedValue({ detail: 'ok' })
    renderWithProviders(<AdminEventsPage />)
    fireEvent.click(await screen.findByRole('button', { name: /Aprobar/ }))
    await waitFor(() => expect(toast.success).toHaveBeenCalledWith('Evento aprobado y publicado en el calendario.'))
    expect(mockedApprove.mock.calls[0][0]).toBe('p1')
  })

  it('si aprobar falla avisa', async () => {
    mockedApprove.mockRejectedValue(new Error('x'))
    renderWithProviders(<AdminEventsPage />)
    fireEvent.click(await screen.findByRole('button', { name: /Aprobar/ }))
    await waitFor(() => expect(toast.error).toHaveBeenCalledWith('No se pudo aprobar el evento.'))
  })

  it('rechazar pide confirmación en el diálogo; cancelado no hace nada, aceptado rechaza y avisa', async () => {
    mockedReject.mockResolvedValue({ detail: 'ok' })
    renderWithProviders(<AdminEventsPage />)
    fireEvent.click(await screen.findByRole('button', { name: /Rechazar/ }))
    const dialogo = await screen.findByRole('alertdialog', { name: 'Rechazar evento' })
    expect(dialogo).toHaveTextContent('¿Rechazar y eliminar el evento Evento p1? Esta acción no se puede deshacer.')
    await enDialogo('Cancelar')
    await waitFor(() => expect(screen.queryByRole('alertdialog')).not.toBeInTheDocument())
    expect(mockedReject).not.toHaveBeenCalled()

    fireEvent.click(screen.getByRole('button', { name: /Rechazar/ }))
    await enDialogo('Rechazar')
    await waitFor(() => expect(toast.success).toHaveBeenCalledWith('Evento rechazado y eliminado.'))
    expect(mockedReject.mock.calls[0][0]).toBe('p1')
  })

  it('si rechazar falla avisa', async () => {
    mockedReject.mockRejectedValue(new Error('x'))
    renderWithProviders(<AdminEventsPage />)
    fireEvent.click(await screen.findByRole('button', { name: /Rechazar/ }))
    await enDialogo('Rechazar')
    await waitFor(() => expect(toast.error).toHaveBeenCalledWith('No se pudo rechazar el evento.'))
  })

  it('elimina un evento publicado con confirmación y avisa; si falla también avisa', async () => {
    renderWithProviders(<AdminEventsPage />)
    await screen.findByText('Evento p1')
    pestaña(/Publicados/)
    fireEvent.click(await screen.findByRole('button', { name: /Eliminar/ }))
    const dialogo = await screen.findByRole('alertdialog', { name: 'Eliminar evento publicado' })
    expect(dialogo).toHaveTextContent('¿Eliminar el evento publicado Evento a1? Esta acción no se puede deshacer.')
    await enDialogo('Cancelar')
    expect(mockedReject).not.toHaveBeenCalled()

    mockedReject.mockResolvedValueOnce({ detail: 'ok' })
    fireEvent.click(await screen.findByRole('button', { name: /Eliminar/ }))
    await enDialogo('Eliminar')
    await waitFor(() => expect(toast.success).toHaveBeenCalledWith('Evento eliminado.'))

    mockedReject.mockRejectedValueOnce(new Error('x'))
    await waitFor(() => expect(screen.queryByRole('alertdialog')).not.toBeInTheDocument())
    fireEvent.click(screen.getByRole('button', { name: /Eliminar/ }))
    await enDialogo('Eliminar')
    await waitFor(() => expect(toast.error).toHaveBeenCalledWith('No se pudo eliminar el evento.'))
  })

  it('sin eventos muestra los vacíos, y esqueletos mientras carga', async () => {
    mockedPending.mockResolvedValue([])
    mockedApproved.mockResolvedValue([])
    const { container } = renderWithProviders(<AdminEventsPage />)
    expect(container.querySelectorAll('.animate-pulse')).toHaveLength(3)
    expect(await screen.findByText('Todo al día')).toBeInTheDocument()
    pestaña(/Publicados/)
    expect(await screen.findByText('No hay eventos publicados.')).toBeInTheDocument()
  })

  it('los publicados muestran esqueletos mientras cargan', async () => {
    mockedApproved.mockReturnValue(new Promise(() => {}))
    const { container } = renderWithProviders(<AdminEventsPage />)
    await screen.findByText('Evento p1')
    pestaña(/Publicados/)
    expect(container.querySelectorAll('.animate-pulse')).toHaveLength(3)
  })

  it('mientras quita el evento, el diálogo dice "Guardando…"', async () => {
    mockedReject.mockReturnValue(new Promise(() => {}))
    renderWithProviders(<AdminEventsPage />)
    fireEvent.click(await screen.findByRole('button', { name: /Rechazar/ }))
    await enDialogo('Rechazar')
    expect(await within(screen.getByRole('alertdialog')).findByRole('button', { name: 'Guardando…' })).toBeDisabled()
  })
})
