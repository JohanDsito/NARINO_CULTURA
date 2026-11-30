import { describe, it, expect, vi, beforeEach, afterEach } from 'vitest'
import { fireEvent, screen, waitFor } from '@testing-library/react'
import { toast } from 'sonner'

import { eventsApi, type Event } from '@/api/events.api'
import ArtistEventCreatePage from '@/pages/events/ArtistEventCreatePage'
import { useAuthStore } from '@/store/authStore'
import { renderWithProviders } from '@/test/render'
import type { User } from '@/types'
import { getButton, getLink } from '@/test/queries'

vi.mock('@/api/events.api', () => ({
  eventsApi: { createArtistEvent: vi.fn(), getEventById: vi.fn(), updateEvent: vi.fn() },
}))
vi.mock('sonner', () => ({ toast: { error: vi.fn(), success: vi.fn(), info: vi.fn() } }))

const mockedCreate = vi.mocked(eventsApi.createArtistEvent)
const mockedGet = vi.mocked(eventsApi.getEventById)
const mockedUpdate = vi.mocked(eventsApi.updateEvent)

/** ISO (UTC) de una hora local escrita en el campo datetime-local. */
const iso = (local: string) => new Date(local).toISOString()

function renderPage() {
  return renderWithProviders(<ArtistEventCreatePage />, { route: '/dashboard/events/new', path: '/dashboard/events/new' })
}

function fillRequired() {
  fireEvent.change(screen.getByLabelText('Nombre del evento *'), { target: { value: '  Concierto andino ' } })
  fireEvent.change(screen.getByLabelText('Tipo de evento *'), { target: { value: 'CONCIERTO' } })
  fireEvent.change(screen.getByLabelText('Lugar *'), { target: { value: ' Teatro Imperial ' } })
  fireEvent.change(screen.getByLabelText('Fecha y hora de inicio *'), { target: { value: '2026-06-01T19:00' } })
}

describe('ArtistEventCreatePage', () => {
  beforeEach(() => {
    vi.clearAllMocks()
    localStorage.clear()
    useAuthStore.setState({ user: { id: 'u1' } as User })
    mockedCreate.mockResolvedValue({} as never)
  })
  afterEach(() => vi.unstubAllGlobals())

  it('valida los campos obligatorios y la URL de entradas', async () => {
    renderPage()
    fireEvent.submit(getButton('Enviar evento').closest('form')!)
    expect(await screen.findByText('El nombre del evento es obligatorio.')).toBeInTheDocument()
    expect(screen.getByText('Selecciona un tipo de evento.')).toBeInTheDocument()
    expect(screen.getByText('El lugar es obligatorio.')).toBeInTheDocument()
    expect(screen.getByText('La fecha es obligatoria.')).toBeInTheDocument()
    expect(mockedCreate).not.toHaveBeenCalled()
  })

  it('rechaza una URL de entradas inválida', async () => {
    renderPage()
    fillRequired()
    const input = screen.getByLabelText(/Link de compra de entradas/)
    fireEvent.change(input, { target: { value: 'esto no es url' } })
    // submit directo: el clic en el botón lo frenaría la validación nativa de type="url"
    fireEvent.submit(getButton('Enviar evento').closest('form')!)
    expect(await screen.findByText('Ingresa una URL válida que empiece por http:// o https://.')).toBeInTheDocument()
  })

  it('rechaza un enlace de entradas que no es http(s), como javascript:', async () => {
    renderPage()
    fillRequired()
    fireEvent.change(screen.getByLabelText(/Link de compra de entradas/), { target: { value: 'javascript:alert(1)' } })
    fireEvent.submit(getButton('Enviar evento').closest('form')!)
    expect(await screen.findByText('Ingresa una URL válida que empiece por http:// o https://.')).toBeInTheDocument()
    expect(mockedCreate).not.toHaveBeenCalled()
  })

  it('mientras se envía, el botón dice "Enviando..." y no deja enviar otra vez', async () => {
    mockedCreate.mockReturnValue(new Promise(() => {}) as never)
    renderPage()
    fillRequired()
    fireEvent.click(getButton('Enviar evento'))
    expect(await screen.findByText('Enviando...')).toBeInTheDocument()
    expect(screen.getByText('Enviando...').closest('button')).toBeDisabled()
  })

  it('en la pestaña de archivo sin elegir ninguno no manda imagen', async () => {
    renderPage()
    fillRequired()
    fireEvent.click(screen.getByText('Subir archivo'))
    fireEvent.click(getButton('Enviar evento'))
    await waitFor(() => expect(mockedCreate).toHaveBeenCalled())
    expect(mockedCreate.mock.calls[0][0]).toMatchObject({ flyer: undefined, image_url: undefined })
  })

  it('envía el evento con valores recortados, fin = inicio por defecto y vuelve al panel', async () => {
    renderPage()
    fillRequired()
    fireEvent.click(getButton('Enviar evento'))
    await waitFor(() => expect(mockedCreate).toHaveBeenCalled())
    expect(mockedCreate.mock.calls[0][0]).toEqual({
      title: 'Concierto andino',
      event_type: 'CONCIERTO',
      location: 'Teatro Imperial',
      start_date: iso('2026-06-01T19:00'),
      end_date: iso('2026-06-01T19:00'),
      description: '',
      ticket_url: undefined,
      flyer: undefined,
      image_url: undefined,
      is_published: false,
    })
    await waitFor(() => expect(toast.success).toHaveBeenCalledWith('Evento enviado para aprobación', expect.any(Object)))
    await waitFor(() => expect(screen.getByTestId('location')).toHaveTextContent('/dashboard/profile'))
  })

  it('para músicos vuelve al perfil de músico', async () => {
    localStorage.setItem('artist_discipline_u1', 'musico')
    renderPage()
    expect(getLink('Cancelar')).toHaveAttribute('href', '/dashboard/musician/profile')
    fillRequired()
    fireEvent.click(getButton('Enviar evento'))
    await waitFor(() => expect(screen.getByTestId('location')).toHaveTextContent('/dashboard/musician/profile'))
  })

  it('sin sesión usa un id vacío y el panel por defecto', () => {
    useAuthStore.setState({ user: null })
    renderPage()
    expect(getLink(/Volver/)).toHaveAttribute('href', '/dashboard/profile')
  })

  it('incluye fecha de fin, descripción, enlace de entradas y la URL del flyer con vista previa', async () => {
    renderPage()
    fillRequired()
    fireEvent.change(screen.getByLabelText('Fecha y hora de fin'), { target: { value: '2026-06-01T22:00' } })
    fireEvent.change(screen.getByLabelText('Descripción'), { target: { value: ' Una noche ' } })
    fireEvent.change(screen.getByLabelText(/Link de compra de entradas/), { target: { value: 'https://tuboleta.com/x' } })
    fireEvent.change(screen.getByPlaceholderText(/drive.google.com/), { target: { value: ' https://img.test/flyer.jpg ' } })
    const preview = screen.getByAltText('Vista previa')
    fireEvent.error(preview)
    expect(preview.style.display).toBe('none')
    fireEvent.click(getButton('Enviar evento'))
    await waitFor(() => expect(mockedCreate).toHaveBeenCalled())
    expect(mockedCreate.mock.calls[0][0]).toMatchObject({
      end_date: iso('2026-06-01T22:00'),
      description: 'Una noche',
      ticket_url: 'https://tuboleta.com/x',
      image_url: 'https://img.test/flyer.jpg',
      flyer: undefined,
    })
  })

  it('sube un archivo de flyer, lo previsualiza, lo quita y lo envía', async () => {
    vi.stubGlobal('URL', Object.assign(URL, { createObjectURL: vi.fn(() => 'blob:flyer'), revokeObjectURL: vi.fn() }))
    const { container } = renderPage()
    fillRequired()
    fireEvent.click(getButton(/Subir archivo/))
    expect(screen.getByText(/"Leer afiche con IA" llena el nombre, el lugar y la fecha por ti/)).toBeInTheDocument()
    const input = container.querySelector('input[type="file"]') as HTMLInputElement
    const clicked = vi.spyOn(input, 'click')
    fireEvent.click(getButton(/Subir flyer desde tu computador/))
    expect(clicked).toHaveBeenCalled()

    fireEvent.change(input, { target: { files: [] } })
    expect(screen.queryByAltText('Vista previa del flyer')).not.toBeInTheDocument()

    const file = new File(['x'], 'flyer.png', { type: 'image/png' })
    fireEvent.change(input, { target: { files: [file] } })
    expect(screen.getByAltText('Vista previa del flyer')).toHaveAttribute('src', 'blob:flyer')
    expect(screen.getByText('flyer.png')).toBeInTheDocument()

    // quitar y volver a elegir
    fireEvent.click(screen.getByRole('button', { name: 'Quitar flyer' }))
    expect(screen.queryByAltText('Vista previa del flyer')).not.toBeInTheDocument()
    fireEvent.change(input, { target: { files: [file] } })

    fireEvent.click(getButton('Enviar evento'))
    await waitFor(() => expect(mockedCreate).toHaveBeenCalled())
    expect(mockedCreate.mock.calls[0][0]).toMatchObject({ flyer: file, image_url: undefined })
  })

  it('cambiar entre pestañas de flyer conserva la URL escrita', () => {
    renderPage()
    fireEvent.change(screen.getByPlaceholderText(/drive.google.com/), { target: { value: 'https://img.test/a.jpg' } })
    fireEvent.click(getButton(/Subir archivo/))
    fireEvent.click(getButton(/URL de imagen/))
    expect(screen.getByPlaceholderText(/drive.google.com/)).toHaveValue('https://img.test/a.jpg')
  })

  it('si el servidor rechaza el evento muestra el error y no navega', async () => {
    mockedCreate.mockRejectedValue(new Error('Fecha inválida'))
    renderPage()
    fillRequired()
    fireEvent.click(getButton('Enviar evento'))
    await waitFor(() => expect(toast.error).toHaveBeenCalledWith('Fecha inválida'))
    expect(screen.getByTestId('location')).toHaveTextContent('/dashboard/events/new')
  })
})

describe('ArtistEventCreatePage: editar un evento en revisión', () => {
  function saved(overrides: Partial<Event> = {}): Event {
    return {
      id: 'e1',
      title: 'Concierto andino',
      description: 'Música de los Andes',
      event_type: 'CONCIERTO',
      start_date: new Date(2030, 5, 1, 19, 0).toISOString(),
      end_date: new Date(2030, 5, 1, 22, 0).toISOString(),
      location: 'Teatro Imperial',
      ticket_url: 'https://tuboleta.com/x',
      is_published: false,
      organizer: { id: 'u1', email: 'a@x.co', first_name: 'Ana', last_name: 'Ruiz' },
      created_at: '',
      updated_at: '',
      ...overrides,
    }
  }
  const renderEdit = () =>
    renderWithProviders(<ArtistEventCreatePage />, { route: '/dashboard/events/e1/edit', path: '/dashboard/events/:id/edit' })

  beforeEach(() => {
    vi.clearAllMocks()
    useAuthStore.setState({ user: { id: 'u1' } as User })
    mockedGet.mockResolvedValue({ data: saved() } as never)
    mockedUpdate.mockResolvedValue({ data: saved() } as never)
  })

  it('arranca con los datos guardados (fechas en hora local) y dice "Guardar cambios"', async () => {
    renderEdit()
    expect(screen.getByText('Cargando evento…')).toBeInTheDocument()
    expect(await screen.findByText('Editar evento')).toBeInTheDocument()
    expect(mockedGet).toHaveBeenCalledWith('e1')
    expect(screen.getByLabelText('Nombre del evento *')).toHaveValue('Concierto andino')
    expect(screen.getByLabelText('Fecha y hora de inicio *')).toHaveValue('2030-06-01T19:00')
    expect(screen.getByLabelText('Fecha y hora de fin')).toHaveValue('2030-06-01T22:00')
    expect(screen.getByLabelText(/Link de compra de entradas/)).toHaveValue('https://tuboleta.com/x')
    expect(getButton('Guardar cambios')).toBeEnabled()
    expect(getLink('Volver')).toHaveAttribute('href', '/events/e1')
    expect(getLink('Cancelar')).toHaveAttribute('href', '/events/e1')
  })

  it('manda solo lo que cambió (el inicio en UTC) y vuelve al evento', async () => {
    renderEdit()
    fireEvent.change(await screen.findByLabelText('Nombre del evento *'), { target: { value: ' Concierto de luz ' } })
    fireEvent.change(screen.getByLabelText('Fecha y hora de inicio *'), { target: { value: '2030-06-02T18:00' } })
    fireEvent.click(getButton('Guardar cambios'))
    await waitFor(() => expect(screen.getByTestId('location').textContent).toBe('/events/e1'))
    expect(mockedUpdate).toHaveBeenCalledWith('e1', { title: 'Concierto de luz', start_date: iso('2030-06-02T18:00') })
    expect(toast.success).toHaveBeenCalledWith('Guardamos los cambios del evento.')
  })

  it('vaciar el enlace de entradas lo borra, y un tipo, lugar, descripción y fin nuevos viajan', async () => {
    renderEdit()
    fireEvent.change(await screen.findByLabelText(/Link de compra de entradas/), { target: { value: '' } })
    fireEvent.change(screen.getByLabelText('Tipo de evento *'), { target: { value: 'TALLER' } })
    fireEvent.change(screen.getByLabelText('Lugar *'), { target: { value: ' Casa de la Cultura ' } })
    fireEvent.change(screen.getByLabelText('Descripción'), { target: { value: '' } })
    fireEvent.change(screen.getByLabelText('Fecha y hora de fin'), { target: { value: '' } })
    fireEvent.change(screen.getByPlaceholderText(/drive.google.com/), { target: { value: 'https://img.test/nuevo.jpg' } })
    fireEvent.click(getButton('Guardar cambios'))
    await waitFor(() => expect(mockedUpdate).toHaveBeenCalled())
    expect(mockedUpdate).toHaveBeenCalledWith('e1', {
      event_type: 'TALLER',
      location: 'Casa de la Cultura',
      description: '',
      ticket_url: '',
      end_date: iso('2030-06-01T19:00'),
      image_url: 'https://img.test/nuevo.jpg',
    })
  })

  it('un archivo de flyer nuevo viaja aunque no cambie nada más', async () => {
    vi.stubGlobal('URL', Object.assign(URL, { createObjectURL: vi.fn(() => 'blob:flyer'), revokeObjectURL: vi.fn() }))
    const { container } = renderEdit()
    await screen.findByText('Editar evento')
    fireEvent.click(screen.getByText('Subir archivo'))
    const file = new File(['x'], 'afiche.png', { type: 'image/png' })
    fireEvent.change(container.querySelector('input[type="file"]')!, { target: { files: [file] } })
    fireEvent.click(getButton('Guardar cambios'))
    await waitFor(() => expect(mockedUpdate).toHaveBeenCalledWith('e1', { flyer: file }))
  })

  it('un evento sin enlace de entradas (null) arranca con el campo vacío', async () => {
    mockedGet.mockResolvedValue({ data: saved({ ticket_url: null }) } as never)
    renderEdit()
    expect(await screen.findByLabelText(/Link de compra de entradas/)).toHaveValue('')
  })

  it('sin cambios no llama al servidor', async () => {
    renderEdit()
    fireEvent.click(await screen.findByText('Guardar cambios'))
    await waitFor(() => expect(toast.info).toHaveBeenCalledWith('No cambiaste nada.'))
    expect(mockedUpdate).not.toHaveBeenCalled()
  })

  it('muestra el mensaje del servidor si rechaza la edición', async () => {
    mockedUpdate.mockRejectedValue(new Error('x'))
    renderEdit()
    fireEvent.change(await screen.findByLabelText('Nombre del evento *'), { target: { value: 'Otro' } })
    fireEvent.click(getButton('Guardar cambios'))
    await waitFor(() => expect(toast.error).toHaveBeenCalled())
  })

  it.each([
    ['ya publicado', { is_published: true }],
    ['de otra persona', { organizer: { id: 'otra', email: 'o@x.co', first_name: 'O', last_name: 'P' } }],
  ])('un evento %s no se edita', async (_caso, overrides) => {
    mockedGet.mockResolvedValue({ data: saved(overrides) } as never)
    renderEdit()
    expect(await screen.findByText('Solo puedes editar tus eventos mientras están en revisión.')).toBeInTheDocument()
    expect(getLink('Ver el evento')).toHaveAttribute('href', '/events/e1')
    expect(screen.queryByText('Guardar cambios')).not.toBeInTheDocument()
  })

  it('un evento que no existe lo dice', async () => {
    mockedGet.mockRejectedValue(new Error('404'))
    renderEdit()
    expect(await screen.findByText('No se encontró este evento.')).toBeInTheDocument()
    expect(getLink('← Volver a eventos')).toHaveAttribute('href', '/events')
  })
})
