import { describe, it, expect, vi, beforeEach, afterEach } from 'vitest'
import { useState } from 'react'
import { fireEvent, render, screen, waitFor } from '@testing-library/react'

import { eventsApi, type Event } from '@/api/events.api'
import { EventCalendar } from '@/components/events/event-calendar'
import { Calendar } from '@/components/ui/calendar'
import { useAuthStore } from '@/store/authStore'
import { renderWithProviders } from '@/test/render'
import type { User } from '@/types'
import { findButton, getButton } from '@/test/queries'

vi.mock('@/api/events.api', async () => {
  const actual = await vi.importActual<typeof import('@/api/events.api')>('@/api/events.api')
  return { ...actual, eventsApi: { getEventsByDateRange: vi.fn() } }
})
// Como el modal real: guarda el borrador en su propio estado y devuelve null mientras está cerrado.
function ModalFalso({ open, onSuccess, onOpenChange }: { open: boolean; onSuccess: () => void; onOpenChange: (o: boolean) => void }) {
  const [borrador, setBorrador] = useState('')
  if (!open) return null
  return (
    <div>
      modal-evento
      <input aria-label="borrador" value={borrador} onChange={(e) => setBorrador(e.target.value)} />
      <button onClick={onSuccess}>guardar-evento</button>
      <button onClick={() => onOpenChange(false)}>cerrar-modal</button>
    </div>
  )
}
vi.mock('@/components/events/event-form-modal', () => ({ EventFormModal: ModalFalso }))

const mockedRange = vi.mocked(eventsApi.getEventsByDateRange)

function ev(id: string, start: string, overrides: Partial<Event> = {}): Event {
  return {
    id,
    title: `Evento ${id}`,
    description: 'Descripción del evento',
    event_type: 'CONCIERTO',
    start_date: start,
    end_date: start,
    location: 'Teatro Imperial',
    is_published: true,
    organizer: { id: 'u1', first_name: 'Olga', last_name: 'Paz' },
    created_at: '',
    updated_at: '',
    ...overrides,
  }
}

describe('Calendar', () => {
  beforeEach(() => {
    vi.useFakeTimers({ toFake: ['Date'] })
    vi.setSystemTime(new Date('2026-05-15T12:00:00'))
  })
  afterEach(() => vi.useRealTimers())

  it('sin control externo navega por su cuenta y avisa del cambio de mes', () => {
    const onMonthChange = vi.fn()
    render(<Calendar events={[]} onMonthChange={onMonthChange} />)
    expect(screen.getByRole('heading', { name: 'mayo 2026' })).toBeInTheDocument()
    fireEvent.click(screen.getByLabelText('Mes siguiente'))
    expect(screen.getByRole('heading', { name: 'junio 2026' })).toBeInTheDocument()
    fireEvent.click(screen.getByLabelText('Mes anterior'))
    fireEvent.click(screen.getByLabelText('Mes anterior'))
    expect(screen.getByRole('heading', { name: 'abril 2026' })).toBeInTheDocument()
    expect(onMonthChange).toHaveBeenCalledTimes(3)
  })

  it('sin control externo ni callback tampoco falla', () => {
    render(<Calendar events={[]} />)
    fireEvent.click(screen.getByLabelText('Mes siguiente'))
    fireEvent.click(screen.getByRole('button', { name: /^10 de junio de 2026/ }))
    expect(screen.getByRole('heading', { name: 'junio 2026' })).toBeInTheDocument()
  })

  it('con mes controlado no cambia solo: delega en onMonthChange', () => {
    const onMonthChange = vi.fn()
    render(<Calendar events={[]} currentMonth={new Date('2026-08-10T00:00:00')} onMonthChange={onMonthChange} />)
    fireEvent.click(screen.getByLabelText('Mes siguiente'))
    expect(screen.getByRole('heading', { name: 'agosto 2026' })).toBeInTheDocument()
    expect(onMonthChange).toHaveBeenCalledWith(expect.any(Date))
  })

  it('como en la app: el número en un círculo, un punto si hay eventos, hoy marcado y la selección en azul', () => {
    const onSelectDate = vi.fn()
    const day = '2026-05-20T10:00:00'
    render(
      <Calendar
        events={[ev('1', day), ev('2', day), ev('4', '2026-05-21T10:00:00')]}
        isLoading
        selectedDate={new Date('2026-05-20T00:00:00')}
        onSelectDate={onSelectDate}
      />,
    )
    expect(screen.getByText('Actualizando eventos...')).toBeInTheDocument()
    expect(screen.getByRole('columnheader', { name: 'Sáb' })).toBeInTheDocument()
    // Los nombres de los eventos no se aprietan en el día: van en su nombre accesible y en el globo del cursor
    expect(screen.queryByText('Evento 1')).not.toBeInTheDocument()
    const elegido = screen.getByRole('button', { name: /^20 de mayo de 2026, 2 eventos: Evento 1, Evento 2$/ })
    expect(elegido).toHaveClass('rounded-full', 'bg-azul-fill', 'text-on-azul')
    expect(elegido).toHaveAttribute('title', 'Evento 1 · Evento 2')
    expect(elegido.querySelector('.bg-on-azul')).not.toBeNull()
    expect(elegido.closest('[role="gridcell"]')).toHaveAttribute('aria-selected', 'true')

    const otro = screen.getByRole('button', { name: /^21 de mayo de 2026, 1 evento: Evento 4$/ })
    expect(otro.querySelector('.bg-naranja-fill')).not.toBeNull()
    expect(otro.closest('[role="gridcell"]')).toHaveAttribute('aria-selected', 'false')
    fireEvent.click(otro)
    expect(onSelectDate).toHaveBeenCalledWith(expect.any(Date))

    const hoy = screen.getByRole('button', { name: /^15 de mayo de 2026, hoy$/ })
    expect(hoy).toHaveClass('ring-azul/60', 'font-bold')
    expect(hoy).not.toHaveAttribute('title')
    expect(hoy.querySelector('.rounded-full')).toBeNull()
    // Los días del mes anterior se ven apagados
    expect(screen.getByRole('button', { name: /^30 de abril de 2026$/ })).toHaveClass('text-text-muted')
  })

  // RNF09 (WCAG 2.1.1): rejilla de WAI-ARIA con un solo día en el orden de tabulación
  describe('con el teclado', () => {
    // El nombre de cada día ya lo comprueban las pruebas de arriba con getByRole. Aquí se busca por el texto que oye el
    // lector de pantalla: getByRole calcula el nombre accesible de los 42 botones en cada consulta y, con la cobertura
    // y toda la suite en paralelo, estas pruebas de muchas teclas pasaban de los 20 s sin que el calendario fallara.
    const dia = (nombre: RegExp) => screen.getByText(nombre, { selector: '.sr-only' }).closest('button')!
    const enTab = () => Array.from(document.querySelectorAll<HTMLButtonElement>('button[data-dia][tabindex="0"]'))

    it('solo un día entra con Tab: el elegido, si no hoy, si no el primero del mes', () => {
      const { rerender } = render(<Calendar events={[]} selectedDate={new Date('2026-05-20T00:00:00')} />)
      expect(screen.getByRole('grid', { name: 'mayo 2026' })).toBeInTheDocument()
      expect(enTab()).toEqual([dia(/^20 de mayo de 2026/)])
      rerender(<Calendar events={[]} />)
      expect(enTab()).toEqual([dia(/^15 de mayo de 2026/)])
      rerender(<Calendar events={[]} currentMonth={new Date('2026-08-10T00:00:00')} />)
      expect(enTab()).toEqual([dia(/^1 de agosto de 2026/)])
    })

    it('las flechas, Inicio y Fin mueven el foco entre los días', () => {
      render(<Calendar events={[]} />)
      dia(/^15 de mayo de 2026/).focus()
      const tecla = (key: string) => fireEvent.keyDown(document.activeElement!, { key })
      tecla('ArrowRight')
      expect(document.activeElement).toBe(dia(/^16 de mayo de 2026/))
      tecla('ArrowDown')
      expect(document.activeElement).toBe(dia(/^23 de mayo de 2026/))
      tecla('ArrowLeft')
      tecla('ArrowUp')
      expect(document.activeElement).toBe(dia(/^15 de mayo de 2026/))
      tecla('Home')
      expect(document.activeElement).toBe(dia(/^10 de mayo de 2026/)) // domingo
      tecla('End')
      expect(document.activeElement).toBe(dia(/^16 de mayo de 2026/)) // sábado
      expect(enTab()).toEqual([document.activeElement])
      tecla('a') // otra tecla no hace nada
      expect(document.activeElement).toBe(dia(/^16 de mayo de 2026/))
    })

    it('al salir del mes con las flechas o con RePág y AvPág cambia de mes y sigue el foco', () => {
      const onMonthChange = vi.fn()
      render(<Calendar events={[]} onMonthChange={onMonthChange} />)
      dia(/^15 de mayo de 2026/).focus()
      fireEvent.keyDown(document.activeElement!, { key: 'PageDown' })
      expect(screen.getByRole('heading', { name: 'junio 2026' })).toBeInTheDocument()
      expect(document.activeElement).toBe(dia(/^15 de junio de 2026/))
      fireEvent.keyDown(document.activeElement!, { key: 'PageUp' })
      fireEvent.keyDown(document.activeElement!, { key: 'PageUp' })
      expect(document.activeElement).toBe(dia(/^15 de abril de 2026/))
      // Del 1 de abril, una flecha a la izquierda lleva al 31 de marzo
      for (let i = 0; i < 2; i++) fireEvent.keyDown(document.activeElement!, { key: 'ArrowUp' })
      fireEvent.keyDown(document.activeElement!, { key: 'ArrowLeft' })
      expect(document.activeElement).toBe(dia(/^31 de marzo de 2026/))
      expect(onMonthChange).toHaveBeenCalledTimes(4)
    })

    it('Enter o Espacio sobre el día lo eligen (es un botón)', () => {
      const onSelectDate = vi.fn()
      render(<Calendar events={[]} onSelectDate={onSelectDate} />)
      const boton = dia(/^18 de mayo de 2026/)
      expect(boton.tagName).toBe('BUTTON')
      fireEvent.click(boton)
      expect(onSelectDate).toHaveBeenCalledWith(new Date(2026, 4, 18))
    })
  })

  it('oculta el aviso de carga cuando no carga', () => {
    render(<Calendar events={[]} />)
    expect(screen.queryByText('Actualizando eventos...')).not.toBeInTheDocument()
    expect(screen.getAllByText('Dom')).toHaveLength(1)
  })
})

describe('EventCalendar', () => {
  beforeEach(() => {
    vi.clearAllMocks()
    vi.useFakeTimers({ toFake: ['Date'] })
    vi.setSystemTime(new Date('2026-05-15T12:00:00'))
    useAuthStore.setState({ user: null })
  })
  afterEach(() => vi.useRealTimers())

  function respond(events: Event[]) {
    mockedRange.mockResolvedValue({ data: events } as never)
  }

  it('carga los eventos del mes visible y muestra los del día seleccionado con todos sus datos', async () => {
    respond([
      ev('1', '2026-05-15T18:00:00', { end_date: '2026-05-15T20:30:00', image_url: 'https://img.test/e.jpg' }),
      ev('0', '2026-05-15T09:00:00', { description: '', location: '', organizer: undefined as never, event_type: 'RARO' as Event['event_type'] }),
      ev('2', '2026-05-16T09:00:00'),
    ])
    renderWithProviders(<EventCalendar />)
    expect(screen.getByText('Cargando eventos...')).toBeInTheDocument()
    expect(await screen.findByText('Eventos: 15 de mayo')).toBeInTheDocument()
    expect(mockedRange).toHaveBeenCalledWith('2026-05-01', '2026-05-31')
    const list = screen.getAllByRole('heading', { level: 3 }).map((h) => h.textContent)
    expect(list).toContain('Eventos: 15 de mayo')
    expect(screen.getByAltText('Evento 1')).toHaveAttribute('src', 'https://img.test/e.jpg')
    expect(screen.getByText('Concierto')).toBeInTheDocument()
    expect(screen.getByText('Otro')).toBeInTheDocument()
    expect(screen.getByText('Teatro Imperial', { selector: 'p.text-text-secondary' })).toBeInTheDocument()
    expect(screen.getByText('Olga Paz')).toBeInTheDocument()
    expect(screen.getByText(/18:00 - 20:30/)).toBeInTheDocument()
    expect(screen.getByText('Descripción del evento', { selector: 'p.text-sm' })).toBeInTheDocument()
  })

  it('ordena los eventos del día por hora', async () => {
    respond([ev('tarde', '2026-05-15T18:00:00'), ev('temprano', '2026-05-15T08:00:00')])
    renderWithProviders(<EventCalendar />)
    await screen.findByText('Eventos: 15 de mayo')
    const titles = screen.getAllByText(/^Evento (tarde|temprano)$/, { selector: '[class*="line-clamp-2"]' }).map((e) => e.textContent)
    expect(titles).toEqual(['Evento temprano', 'Evento tarde'])
  })

  it('sin eventos ese día lo indica; al cambiar de mes o de día se actualiza', async () => {
    respond([ev('2', '2026-05-16T09:00:00')])
    renderWithProviders(<EventCalendar />)
    expect(await screen.findByText('No hay eventos para este día')).toBeInTheDocument()
    fireEvent.click(screen.getByRole('button', { name: /^16 de mayo de 2026/ }))
    expect(screen.getByText('Eventos: 16 de mayo')).toBeInTheDocument()
    expect(screen.queryByText('No hay eventos para este día')).not.toBeInTheDocument()

    fireEvent.click(screen.getByLabelText('Mes siguiente'))
    await waitFor(() => expect(mockedRange).toHaveBeenLastCalledWith('2026-06-01', '2026-06-30'))
    expect(screen.getByText('Eventos: 16 de junio')).toBeInTheDocument()
  })

  it('si falla la carga avisa', async () => {
    mockedRange.mockRejectedValue(new Error('x'))
    renderWithProviders(<EventCalendar />)
    expect(await screen.findByText('No se pudieron cargar los eventos. Intenta de nuevo más tarde.')).toBeInTheDocument()
  })

  it('solo administración con el botón activado ve "Agregar evento"; al guardar recarga', async () => {
    respond([])
    useAuthStore.setState({ user: { id: 'u', role: 'admin' } as User })
    const { unmount } = renderWithProviders(<EventCalendar showCreateButton />)
    fireEvent.click(await findButton('+ Agregar evento'))
    expect(await screen.findByText(/modal-evento/)).toBeInTheDocument()
    const calls = mockedRange.mock.calls.length
    fireEvent.click(getButton('guardar-evento'))
    expect(screen.queryByText(/modal-evento/)).not.toBeInTheDocument()
    await waitFor(() => expect(mockedRange.mock.calls.length).toBeGreaterThan(calls))
    unmount()

    renderWithProviders(<EventCalendar />)
    await screen.findByText('Eventos')
    expect(screen.queryByRole('button', { name: '+ Agregar evento' })).not.toBeInTheDocument()
  })

  it('al cerrar el formulario sin guardar, lo escrito sigue ahí al volver a abrirlo', async () => {
    respond([])
    useAuthStore.setState({ user: { id: 'u', role: 'admin' } as User })
    renderWithProviders(<EventCalendar showCreateButton />)
    fireEvent.click(await findButton('+ Agregar evento'))
    fireEvent.change(await screen.findByLabelText('borrador'), { target: { value: 'Concierto en la plaza' } })
    fireEvent.click(getButton('cerrar-modal'))
    expect(screen.queryByText(/modal-evento/)).not.toBeInTheDocument()
    fireEvent.click(getButton('+ Agregar evento'))
    expect(await screen.findByLabelText('borrador')).toHaveValue('Concierto en la plaza')
  })

  it('la gestora cultural también puede agregar; un comprador no, aunque el botón esté activado', async () => {
    respond([])
    useAuthStore.setState({ user: { id: 'u', role: 'cultural_manager' } as User })
    const { unmount } = renderWithProviders(<EventCalendar showCreateButton />)
    fireEvent.click(await findButton('+ Agregar evento'))
    fireEvent.click(getButton('cerrar-modal'))
    expect(screen.queryByText(/modal-evento/)).not.toBeInTheDocument()
    unmount()

    useAuthStore.setState({ user: { id: 'u', role: 'buyer' } as User })
    renderWithProviders(<EventCalendar showCreateButton />)
    await screen.findByText('Eventos')
    expect(screen.queryByRole('button', { name: '+ Agregar evento' })).not.toBeInTheDocument()
  })

  it('sin encabezado, el mes y el día son h2 (van bajo el h1 de la página); con encabezado son h3, bajo su h2', async () => {
    respond([])
    const { unmount } = renderWithProviders(<EventCalendar conEncabezado={false} />)
    await screen.findByText(/^Eventos: /)
    expect(screen.getAllByRole('heading', { level: 2 }).map((h) => h.textContent)).toEqual([
      expect.stringMatching(/^\w+ \d{4}$/),
      expect.stringMatching(/^Eventos: /),
    ])
    expect(screen.queryAllByRole('heading', { level: 3 })).toHaveLength(0)
    unmount()

    renderWithProviders(<EventCalendar />)
    await screen.findByText(/^Eventos: /)
    expect(screen.getAllByRole('heading', { level: 2 }).map((h) => h.textContent)).toEqual(['Eventos'])
    expect(screen.getAllByRole('heading', { level: 3 }).map((h) => h.textContent)).toEqual([
      expect.stringMatching(/^\w+ \d{4}$/),
      expect.stringMatching(/^Eventos: /),
    ])
  })

  it('sin encabezado (la agenda ya tiene su título) no repite «Eventos» y conserva el botón de agregar', async () => {
    respond([])
    useAuthStore.setState({ user: { id: 'u', role: 'admin' } as User })
    renderWithProviders(<EventCalendar showCreateButton conEncabezado={false} />)
    expect(await findButton('+ Agregar evento')).toBeInTheDocument()
    expect(screen.queryByRole('heading', { name: 'Eventos' })).not.toBeInTheDocument()
    expect(screen.queryByText('Agenda cultural')).not.toBeInTheDocument()
  })
})
