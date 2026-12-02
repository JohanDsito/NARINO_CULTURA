import { describe, it, expect, vi, beforeEach, afterEach } from 'vitest'
import { fireEvent, screen, waitFor } from '@testing-library/react'
import { AxiosError, type AxiosResponse } from 'axios'

import { eventsApi, type Event, type FlyerSuggestion } from '@/api/events.api'
import ArtistEventCreatePage from '@/pages/events/ArtistEventCreatePage'
import { useAuthStore } from '@/store/authStore'
import { renderWithProviders } from '@/test/render'
import type { User } from '@/types'
import { getButton } from '@/test/queries'

// Se conservan los valores reales del módulo (parseFlyerSuggestion); solo se simulan las llamadas
vi.mock('@/api/events.api', async (importOriginal) => ({
  ...(await importOriginal<typeof import('@/api/events.api')>()),
  eventsApi: { createArtistEvent: vi.fn(), getEventById: vi.fn(), updateEvent: vi.fn(), extractFromFlyer: vi.fn() },
}))
vi.mock('sonner', () => ({ toast: { error: vi.fn(), success: vi.fn(), info: vi.fn() } }))

const mockedExtract = vi.mocked(eventsApi.extractFromFlyer)
const mockedCreate = vi.mocked(eventsApi.createArtistEvent)
const mockedGet = vi.mocked(eventsApi.getEventById)
const mockedUpdate = vi.mocked(eventsApi.updateEvent)

const LECTURA: FlyerSuggestion = {
  readByAi: true,
  title: 'Noche de Marimba',
  description: 'Con invitados del Pacífico',
  event_type: 'CONCIERTO',
  location: 'Teatro Imperial',
  start: new Date(2031, 4, 1, 19, 0),
  end: new Date(2031, 4, 1, 22, 0),
}
const TITULO_DIALOGO = '¿Reemplazar lo que ya escribiste?'

const campo = (etiqueta: string | RegExp) => screen.getByLabelText(etiqueta) as HTMLInputElement

/** Abre la pestaña de archivo, elige el afiche y devuelve el archivo elegido. */
function elegirAfiche(container: HTMLElement, file = new File(['x'], 'afiche.png', { type: 'image/png' })) {
  fireEvent.click(getButton(/Subir archivo/))
  fireEvent.change(container.querySelector('input[type="file"]')!, { target: { files: [file] } })
  return file
}

describe('ArtistEventCreatePage: leer afiche con IA', () => {
  const renderPage = () =>
    renderWithProviders(<ArtistEventCreatePage />, { route: '/dashboard/events/new', path: '/dashboard/events/new' })

  beforeEach(() => {
    vi.clearAllMocks()
    useAuthStore.setState({ user: { id: 'u1' } as User })
    vi.stubGlobal('URL', Object.assign(URL, { createObjectURL: vi.fn(() => 'blob:afiche'), revokeObjectURL: vi.fn() }))
    mockedCreate.mockResolvedValue({} as never)
  })
  afterEach(() => vi.unstubAllGlobals())

  it('el botón aparece cuando hay un afiche elegido', () => {
    const { container } = renderPage()
    fireEvent.click(getButton(/Subir archivo/))
    expect(screen.queryByText('Leer afiche con IA')).not.toBeInTheDocument()
    elegirAfiche(container)
    expect(getButton('Leer afiche con IA')).toBeEnabled()
  })

  it('con el formulario vacío lo llena todo, avisa que se revise y el afiche se envía como flyer', async () => {
    mockedExtract.mockResolvedValue(LECTURA)
    const { container } = renderPage()
    const file = elegirAfiche(container)
    fireEvent.click(getButton('Leer afiche con IA'))

    expect(
      await screen.findByText('Llenamos el formulario con lo que leímos del afiche. Revisa los datos antes de enviar.'),
    ).toBeInTheDocument()
    expect(mockedExtract).toHaveBeenCalledWith(file)
    expect(screen.queryByText(TITULO_DIALOGO)).not.toBeInTheDocument()
    expect(campo('Nombre del evento *')).toHaveValue('Noche de Marimba')
    expect(campo('Tipo de evento *')).toHaveValue('CONCIERTO')
    expect(campo('Lugar *')).toHaveValue('Teatro Imperial')
    expect(campo(/Descripción/)).toHaveValue('Con invitados del Pacífico')
    expect(campo('Fecha y hora de inicio *')).toHaveValue('2031-05-01T19:00')
    expect(campo('Fecha y hora de fin')).toHaveValue('2031-05-01T22:00')

    fireEvent.click(getButton('Enviar evento'))
    await waitFor(() => expect(mockedCreate).toHaveBeenCalled())
    expect(mockedCreate.mock.calls[0][0]).toMatchObject({ title: 'Noche de Marimba', flyer: file })
  })

  it('mientras lee, el botón dice "Leyendo el afiche…" y no se puede volver a tocar', async () => {
    mockedExtract.mockReturnValue(new Promise(() => {}))
    const { container } = renderPage()
    elegirAfiche(container)
    fireEvent.click(getButton('Leer afiche con IA'))
    expect(await screen.findByText('Leyendo el afiche…')).toBeInTheDocument()
    expect(getButton('Leyendo el afiche…')).toBeDisabled()
  })

  it('si ya escribiste algo distinto pregunta; "Conservar lo mío" lo deja y solo llena lo vacío', async () => {
    mockedExtract.mockResolvedValue(LECTURA)
    const { container } = renderPage()
    fireEvent.change(campo('Nombre del evento *'), { target: { value: 'Mi concierto' } })
    fireEvent.change(campo('Lugar *'), { target: { value: 'Casa de la Cultura' } })
    elegirAfiche(container)
    fireEvent.click(getButton('Leer afiche con IA'))

    expect(await screen.findByText(TITULO_DIALOGO)).toBeInTheDocument()
    expect(
      screen.getByText(
        'El afiche trae otros datos para el nombre y el lugar. Si no los reemplazas, solo llenamos lo que está vacío.',
      ),
    ).toBeInTheDocument()
    fireEvent.click(getButton('Conservar lo mío'))

    expect(screen.queryByText(TITULO_DIALOGO)).not.toBeInTheDocument()
    expect(campo('Nombre del evento *')).toHaveValue('Mi concierto')
    expect(campo('Lugar *')).toHaveValue('Casa de la Cultura')
    expect(campo(/Descripción/)).toHaveValue('Con invitados del Pacífico')
    expect(campo('Fecha y hora de inicio *')).toHaveValue('2031-05-01T19:00')
    expect(
      screen.getByText(
        'Llenamos lo que estaba vacío con lo que leímos del afiche y conservamos lo que ya escribiste. Revisa los datos antes de enviar.',
      ),
    ).toBeInTheDocument()
  })

  it('"Reemplazar" cambia lo escrito por lo que leyó', async () => {
    mockedExtract.mockResolvedValue(LECTURA)
    const { container } = renderPage()
    fireEvent.change(campo('Nombre del evento *'), { target: { value: 'Mi concierto' } })
    elegirAfiche(container)
    fireEvent.click(getButton('Leer afiche con IA'))
    fireEvent.click(await screen.findByRole('button', { name: 'Reemplazar' }))

    expect(campo('Nombre del evento *')).toHaveValue('Noche de Marimba')
    expect(screen.getByText(/^Llenamos el formulario con lo que leímos del afiche\./)).toBeInTheDocument()
  })

  it('si lo escrito es lo mismo que leyó, no pregunta', async () => {
    mockedExtract.mockResolvedValue(LECTURA)
    const { container } = renderPage()
    fireEvent.change(campo('Nombre del evento *'), { target: { value: ' Noche de Marimba ' } })
    elegirAfiche(container)
    fireEvent.click(getButton('Leer afiche con IA'))
    expect(await screen.findByText(/^Llenamos el formulario/)).toBeInTheDocument()
    expect(screen.queryByText(TITULO_DIALOGO)).not.toBeInTheDocument()
  })

  it('sin fecha en el afiche lo avisa; un fin anterior al inicio no se usa', async () => {
    mockedExtract.mockResolvedValue({ readByAi: true, title: 'Feria', end: new Date(2031, 4, 1, 22, 0) })
    const { container } = renderPage()
    elegirAfiche(container)
    fireEvent.click(getButton('Leer afiche con IA'))
    expect(
      await screen.findByText(
        'Llenamos el formulario con lo que leímos del afiche. Revisa los datos antes de enviar. No encontramos la fecha: elígela tú.',
      ),
    ).toBeInTheDocument()
    expect(campo('Fecha y hora de fin')).toHaveValue('')

    mockedExtract.mockResolvedValue({ ...LECTURA, end: new Date(2031, 4, 1, 18, 0) })
    fireEvent.change(campo('Nombre del evento *'), { target: { value: '' } })
    fireEvent.click(getButton('Leer afiche con IA'))
    await waitFor(() => expect(campo('Fecha y hora de inicio *')).toHaveValue('2031-05-01T19:00'))
    expect(campo('Fecha y hora de fin')).toHaveValue('')
  })

  it('si el servidor no pudo usar la IA, lo dice y no toca el formulario', async () => {
    mockedExtract.mockResolvedValue({ readByAi: false, title: 'Algo' })
    const { container } = renderPage()
    elegirAfiche(container)
    fireEvent.click(getButton('Leer afiche con IA'))
    expect(await screen.findByText('Ahora no podemos leer afiches. Completa los datos a mano.')).toBeInTheDocument()
    expect(campo('Nombre del evento *')).toHaveValue('')
  })

  it('avisa formatos y tope, y el selector ofrece solo esos formatos', () => {
    const { container } = renderPage()
    fireEvent.click(getButton(/Subir archivo/))
    expect(screen.getByText('JPEG, PNG, WebP o HEIC, de hasta 5 MB.')).toBeInTheDocument()
    expect(container.querySelector('input[type="file"]')).toHaveAttribute('accept', 'image/jpeg,image/png,image/webp,image/heic')
  })

  it('un afiche de más de 5 MB o en otro formato no se elige: lo avisa y no se puede leer ni subir', () => {
    const { container } = renderPage()
    const grande = new File(['x'], 'grande.png', { type: 'image/png' })
    Object.defineProperty(grande, 'size', { value: 5 * 1024 * 1024 + 1 })
    elegirAfiche(container, grande)
    expect(screen.getByRole('alert')).toHaveTextContent('El afiche no puede pesar más de 5 MB.')
    expect(screen.queryByRole('button', { name: 'Leer afiche con IA' })).not.toBeInTheDocument()

    fireEvent.change(container.querySelector('input[type="file"]')!, {
      target: { files: [new File(['GIF89a'], 'animado.gif', { type: 'image/gif' })] },
    })
    expect(screen.getByRole('alert')).toHaveTextContent('El afiche debe ser una imagen JPEG, PNG, WebP o HEIC.')
    expect(screen.queryByRole('button', { name: 'Leer afiche con IA' })).not.toBeInTheDocument()
    expect(mockedExtract).not.toHaveBeenCalled()
  })

  it('si el servidor rechaza el afiche muestra su mensaje; elegir otro lo borra', async () => {
    mockedExtract.mockRejectedValue(
      new AxiosError('x', 'ERR', undefined, undefined, {
        status: 400,
        data: { flyer: ['El afiche debe ser una imagen JPEG, PNG, WebP o HEIC.'] },
      } as AxiosResponse),
    )
    const { container } = renderPage()
    elegirAfiche(container)
    fireEvent.click(getButton('Leer afiche con IA'))
    expect(await screen.findByRole('alert')).toHaveTextContent('El afiche debe ser una imagen JPEG, PNG, WebP o HEIC.')

    fireEvent.change(container.querySelector('input[type="file"]')!, {
      target: { files: [new File(['y'], 'otro.png', { type: 'image/png' })] },
    })
    expect(screen.queryByRole('alert')).not.toBeInTheDocument()
  })

  it('si se quita el afiche mientras se lee, la respuesta que llega tarde no se aplica', async () => {
    let responder!: (s: FlyerSuggestion) => void
    let fallar!: (e: Error) => void
    mockedExtract
      .mockReturnValueOnce(new Promise((resolve) => (responder = resolve)))
      .mockReturnValueOnce(new Promise((_, reject) => (fallar = reject)))
    const { container } = renderPage()
    elegirAfiche(container)
    fireEvent.click(getButton('Leer afiche con IA'))
    fireEvent.click(screen.getByRole('button', { name: 'Quitar flyer' }))
    responder(LECTURA)
    await waitFor(() => expect(getButton(/Subir flyer/)).toBeInTheDocument())
    expect(campo('Nombre del evento *')).toHaveValue('')
    expect(screen.queryByRole('status')).not.toBeInTheDocument()

    // Lo mismo con un error: se elige otro afiche y el error del anterior no aparece
    elegirAfiche(container)
    fireEvent.click(getButton('Leer afiche con IA'))
    elegirAfiche(container, new File(['z'], 'nuevo.png', { type: 'image/png' }))
    fallar(new Error('red'))
    await waitFor(() => expect(getButton('Leer afiche con IA')).toBeEnabled())
    expect(screen.queryByRole('alert')).not.toBeInTheDocument()
  })

  it('al editar, lo que llena el afiche se marca como cambiado y viaja en el PATCH', async () => {
    const saved: Event = {
      id: 'e1',
      title: 'Concierto andino',
      description: 'Música de los Andes',
      event_type: 'CONCIERTO',
      start_date: new Date(2030, 5, 1, 19, 0).toISOString(),
      end_date: new Date(2030, 5, 1, 22, 0).toISOString(),
      location: 'Teatro Imperial',
      ticket_url: '',
      is_published: false,
      organizer: { id: 'u1', email: 'a@x.co', first_name: 'Ana', last_name: 'Ruiz' },
      created_at: '',
      updated_at: '',
    }
    mockedGet.mockResolvedValue({ data: saved } as never)
    mockedUpdate.mockResolvedValue({ data: saved } as never)
    mockedExtract.mockResolvedValue({ readByAi: true, title: 'Noche de Marimba', location: 'Teatro Imperial' })
    const { container } = renderWithProviders(<ArtistEventCreatePage />, {
      route: '/dashboard/events/e1/edit',
      path: '/dashboard/events/:id/edit',
    })
    await screen.findByText('Editar evento')
    const file = elegirAfiche(container)
    fireEvent.click(getButton('Leer afiche con IA'))
    // El lugar es el mismo: solo pregunta por el nombre
    expect(
      await screen.findByText(
        'El afiche trae otros datos para el nombre. Si no los reemplazas, solo llenamos lo que está vacío.',
      ),
    ).toBeInTheDocument()
    fireEvent.click(getButton('Reemplazar'))
    fireEvent.click(getButton('Guardar cambios'))
    await waitFor(() => expect(mockedUpdate).toHaveBeenCalled())
    expect(mockedUpdate).toHaveBeenCalledWith('e1', { title: 'Noche de Marimba', flyer: file })
  })
})
