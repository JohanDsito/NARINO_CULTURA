import { afterEach, beforeEach, describe, expect, it, vi } from 'vitest'
import { act, fireEvent, screen, waitFor, within } from '@testing-library/react'
import { AxiosError, AxiosHeaders } from 'axios'
import { toast } from 'sonner'

import { createPilotSession, deletePilotSession, enviarALaHoja, getPilotSessions } from '@/api/pilot.api'
import AdminPilotPage from '@/pages/admin/AdminPilotPage'
import { makeSesionGuiada, makeTareaGuiada } from '@/test/fixtures'
import { renderWithProviders } from '@/test/render'

vi.mock('@/api/pilot.api', () => ({
  getPilotSessions: vi.fn(),
  createPilotSession: vi.fn(),
  deletePilotSession: vi.fn(),
  enviarALaHoja: vi.fn(),
}))
vi.mock('sonner', () => ({ toast: { success: vi.fn(), error: vi.fn() } }))
const mockedList = vi.mocked(getPilotSessions)
const mockedCreate = vi.mocked(createPilotSession)
const mockedDelete = vi.mocked(deletePilotSession)
const mockedEnviar = vi.mocked(enviarALaHoja)

/** Un error de DRF con su cuerpo, como lo devuelve axios. */
function errorApi(status: number, data: unknown) {
  const config = { headers: new AxiosHeaders() }
  return new AxiosError('error', String(status), config, null, { status, statusText: '', headers: {}, config, data })
}

const terminada = makeSesionGuiada({
  participant_email: 'p01@test.com',
  linked: true,
  started_at: '2026-12-02T14:55:00Z',
  finished_at: '2026-12-02T15:20:00Z',
  current: null,
  tasks: [
    makeTareaGuiada({ status: 'terminada', seconds: 95, result: 'A', helps: 1, errors: 2, detail: 'Cuenta verificada y sesión iniciada.' }),
    makeTareaGuiada({ id: 'T4', status: 'no_pudo', seconds: 180, result: 'N', helps: 3 }),
    makeTareaGuiada({ id: 'T7', status: 'terminada', seconds: 61, result: 'S' }),
  ],
})

async function abrirSesion(codigo = 'P01') {
  fireEvent.click(await screen.findByRole('button', { name: new RegExp(`^${codigo} ·`) }))
}

const tarea = (id: string) => screen.getByRole('listitem', { name: new RegExp(`^${id}:`) })

describe('AdminPilotPage («Monitoreo del piloto», prueba guiada)', () => {
  beforeEach(() => {
    localStorage.clear()
    vi.clearAllMocks()
  })
  afterEach(() => vi.restoreAllMocks())

  it('sin sesiones lo dice', async () => {
    mockedList.mockResolvedValue([])
    renderWithProviders(<AdminPilotPage />)
    expect(screen.getByText('Cargando las sesiones…')).toBeInTheDocument()
    expect(await screen.findByText('Aún no hay sesiones.')).toBeInTheDocument()
  })

  it('si no puede cargar muestra el motivo', async () => {
    mockedList.mockRejectedValue(errorApi(403, { detail: 'No tienes permiso para realizar esta acción.' }))
    renderWithProviders(<AdminPilotPage />)
    expect(await screen.findByRole('alert')).toHaveTextContent('No tienes permiso para realizar esta acción.')
  })

  it('crea la sesión, la abre y muestra el código de ingreso para dictarlo', async () => {
    mockedList.mockResolvedValue([])
    const nueva = makeSesionGuiada({ id: 'ses-9', code: 'P02', profile: 'Comprador', client: 'Web', join_code: 'XK7M2P' })
    mockedCreate.mockResolvedValue(nueva)
    renderWithProviders(<AdminPilotPage />)
    await screen.findByText('Aún no hay sesiones.')

    fireEvent.change(screen.getByLabelText('Código del participante'), { target: { value: 'p02 ' } })
    fireEvent.change(screen.getByLabelText('Observador'), { target: { value: ' Johan ' } })
    fireEvent.change(screen.getByLabelText('Perfil'), { target: { value: 'Comprador' } })
    fireEvent.change(screen.getByLabelText('Cliente que usará'), { target: { value: 'Web' } })
    mockedList.mockResolvedValue([nueva])
    fireEvent.click(screen.getByRole('button', { name: 'Crear la sesión' }))

    await waitFor(() => expect(mockedCreate).toHaveBeenCalledWith({ code: 'P02', observer: 'Johan', profile: 'Comprador', client: 'Web' }))
    expect(await screen.findByLabelText('Código de ingreso')).toHaveTextContent('XK7M2P')
    expect(screen.getByText(/Díctaselo al participante/)).toBeInTheDocument()
    expect(screen.getByRole('button', { name: /^P02 ·/ })).toHaveAttribute('aria-pressed', 'true')
    // El formulario queda listo para el siguiente participante
    expect(screen.getByLabelText('Código del participante')).toHaveValue('')
  })

  it('mientras crea lo dice, y una sesión creada antes de que cargue la lista igual se abre', async () => {
    mockedList.mockReturnValue(new Promise(() => {}))
    let responder!: (s: ReturnType<typeof makeSesionGuiada>) => void
    mockedCreate.mockReturnValue(new Promise((r) => (responder = r)))
    renderWithProviders(<AdminPilotPage />)
    fireEvent.change(screen.getByLabelText('Código del participante'), { target: { value: 'P03' } })
    fireEvent.click(screen.getByRole('button', { name: 'Crear la sesión' }))
    expect(await screen.findByRole('button', { name: 'Creando…' })).toBeDisabled()
    await act(async () => responder(makeSesionGuiada({ id: 'ses-3', code: 'P03', join_code: 'QWE789' })))
    expect(await screen.findByLabelText('Código de ingreso')).toHaveTextContent('QWE789')
  })

  it('muestra cada error de campo del backend, y un error general si no es de un campo', async () => {
    mockedList.mockResolvedValue([])
    mockedCreate.mockRejectedValueOnce(
      errorApi(400, { code: 'Usa el código del participante: P01, P02…', profile: 'Elige el perfil del participante.' }),
    )
    renderWithProviders(<AdminPilotPage />)
    await screen.findByText('Aún no hay sesiones.')
    fireEvent.click(screen.getByRole('button', { name: 'Crear la sesión' }))
    expect(await screen.findByText('Usa el código del participante: P01, P02…')).toBeInTheDocument()
    expect(screen.getByText('Elige el perfil del participante.')).toBeInTheDocument()
    expect(screen.queryByRole('alert')).not.toBeInTheDocument()

    mockedCreate.mockRejectedValueOnce(new Error('Network Error'))
    fireEvent.click(screen.getByRole('button', { name: 'Crear la sesión' }))
    expect(await screen.findByRole('alert')).toHaveTextContent('Network Error')
  })

  it('en vivo: el tiempo de la tarea en curso avanza y se ven ayudas, errores y resultados', async () => {
    vi.useFakeTimers({ shouldAdvanceTime: true })
    try {
      const enCurso = makeSesionGuiada({
        now: new Date(Date.now()).toISOString(),
        tasks: [
          makeTareaGuiada({ status: 'en_curso', started_at: new Date(Date.now() - 60_000).toISOString(), helps: 1, errors: 2 }),
          makeTareaGuiada({ id: 'T4' }),
          makeTareaGuiada({ id: 'T7' }),
        ],
      })
      // Cada consulta trae la hora del servidor de ese momento, como el backend
      mockedList.mockImplementation(async () => [{ ...enCurso, now: new Date(Date.now()).toISOString() }])
      renderWithProviders(<AdminPilotPage />)
      expect(await screen.findByRole('button', { name: /^P01 ·/ })).toHaveTextContent('P01 · Gestor · App Android — Haciendo T1')
      await abrirSesion()
      const t1 = tarea('T1')
      expect(within(t1).getByLabelText('Tiempo de T1')).toHaveTextContent('1:00')
      expect(within(t1).getByText('En curso')).toBeInTheDocument()
      expect(within(t1).getByText('Ayudas: 1')).toBeInTheDocument()
      expect(within(t1).getByText('Errores: 2')).toBeInTheDocument()
      expect(within(t1).getByLabelText('Resultado de T1')).toHaveTextContent('Resultado: –')
      await act(async () => {
        await vi.advanceTimersByTimeAsync(3_000)
      })
      expect(within(t1).getByLabelText('Tiempo de T1')).toHaveTextContent('1:03')
      expect(screen.getByText('Aún no inicia sesión con su cuenta.')).toBeInTheDocument()

      // Pasado el máximo, el tiempo se ve en rojo
      await act(async () => {
        await vi.advanceTimersByTimeAsync(180_000)
      })
      expect(within(t1).getByLabelText('Tiempo de T1')).toHaveClass('text-error')
    } finally {
      vi.useRealTimers()
    }
  })

  it('las notas y los incidentes del observador se guardan con la sesión', async () => {
    mockedList.mockResolvedValue([terminada])
    const { unmount } = renderWithProviders(<AdminPilotPage />)
    await abrirSesion()
    expect(screen.getByText('Cuenta: p01@test.com')).toBeInTheDocument()
    expect(within(tarea('T1')).getByText('Cuenta verificada y sesión iniciada.')).toBeInTheDocument()
    expect(within(tarea('T4')).getByText('No pudo')).toBeInTheDocument()
    expect(within(tarea('T4')).getByLabelText('Resultado de T4')).toHaveTextContent('Resultado: N')
    fireEvent.change(within(tarea('T1')).getByLabelText('Qué pasó en T1'), { target: { value: 'buscó el botón' } })

    // Los incidentes solo se anotan en las tareas de su perfil
    expect(screen.getAllByRole('option').map((o) => o.textContent)).toEqual(expect.arrayContaining(['T1', 'T4', 'T7']))
    expect(screen.queryByRole('option', { name: 'T2' })).not.toBeInTheDocument()
    expect(screen.getByRole('button', { name: 'Anotar' })).toBeDisabled()
    fireEvent.change(screen.getByLabelText('Tarea'), { target: { value: 'T4' } })
    fireEvent.change(screen.getByLabelText('Módulo'), { target: { value: 'Búsqueda y música' } })
    fireEvent.change(screen.getByLabelText('Severidad'), { target: { value: '2' } })
    fireEvent.change(screen.getByLabelText('Qué pasó'), { target: { value: 'no encontró la búsqueda' } })
    fireEvent.click(screen.getByRole('button', { name: 'Anotar' }))
    fireEvent.change(screen.getByLabelText('Qué pasó'), { target: { value: 'otro' } })
    fireEvent.click(screen.getByRole('button', { name: 'Anotar' }))
    const anotados = screen.getByRole('list', { name: 'Incidentes anotados' })
    expect(within(anotados).getAllByRole('listitem')).toHaveLength(2)
    fireEvent.click(within(anotados).getAllByRole('button', { name: 'Quitar' })[1])
    expect(within(anotados).getByText('T4 · Búsqueda y música · severidad 2: no encontró la búsqueda')).toBeInTheDocument()
    expect(screen.getByLabelText('Qué pasó')).toHaveValue('')

    // Al volver a la consola siguen ahí
    unmount()
    renderWithProviders(<AdminPilotPage />)
    await abrirSesion()
    expect(within(tarea('T1')).getByLabelText('Qué pasó en T1')).toHaveValue('buscó el botón')
    expect(screen.getByText('T4 · Búsqueda y música · severidad 2: no encontró la búsqueda')).toBeInTheDocument()
  })

  it('envía a la hoja solo con la prueba terminada y la conexión configurada', async () => {
    const enMarcha = makeSesionGuiada({ id: 'ses-2', code: 'P02' })
    mockedList.mockResolvedValue([enMarcha, terminada])
    renderWithProviders(<AdminPilotPage />)

    await abrirSesion('P02')
    expect(screen.getByRole('list', { name: 'Lo que falta' })).toHaveTextContent('El participante aún no termina: T1, T4, T7.')
    expect(screen.getByRole('button', { name: 'Enviar a la hoja' })).toBeDisabled()

    await abrirSesion('P01')
    expect(screen.queryByRole('list', { name: 'Lo que falta' })).not.toBeInTheDocument()
    expect(screen.getByRole('button', { name: 'Enviar a la hoja' })).toBeDisabled()
    fireEvent.change(screen.getByLabelText('URL de la aplicación web (Apps Script)'), { target: { value: ' https://script.test/exec ' } })
    fireEvent.change(screen.getByLabelText('Clave de envío'), { target: { value: ' clave ' } })
    expect(localStorage.getItem('piloto.urlHoja')).toBe(' https://script.test/exec ')

    let terminar!: () => void
    mockedEnviar.mockReturnValueOnce(new Promise<void>((r) => (terminar = r)))
    fireEvent.click(screen.getByRole('button', { name: 'Enviar a la hoja' }))
    expect(await screen.findByRole('button', { name: 'Enviando…' })).toBeDisabled()
    await act(async () => terminar())
    await waitFor(() => expect(toast.success).toHaveBeenCalledWith('Enviamos la sesión P01 a la hoja.'))
    const [url, clave, fila] = mockedEnviar.mock.calls[0]
    expect([url, clave]).toEqual(['https://script.test/exec', 'clave'])
    expect(fila).toMatchObject({ codigo: 'P01', correo: 'p01@test.com', fin: '2026-12-02T15:20:00Z' })

    mockedEnviar.mockRejectedValueOnce(new Error('Clave incorrecta.')).mockRejectedValueOnce('raro')
    fireEvent.click(screen.getByRole('button', { name: 'Enviar a la hoja' }))
    await waitFor(() => expect(toast.error).toHaveBeenCalledWith('Clave incorrecta.'))
    fireEvent.click(screen.getByRole('button', { name: 'Enviar a la hoja' }))
    await waitFor(() => expect(toast.error).toHaveBeenCalledWith('No se pudo enviar.'))
  })

  it('la conexión con la hoja se recuerda, y sin almacenamiento la consola igual funciona', async () => {
    localStorage.setItem('piloto.urlHoja', 'https://script.test/exec')
    localStorage.setItem('piloto.claveHoja', 'clave')
    mockedList.mockResolvedValue([terminada])
    const { unmount } = renderWithProviders(<AdminPilotPage />)
    await abrirSesion()
    expect(screen.getByRole('button', { name: 'Enviar a la hoja' })).toBeEnabled()
    unmount()

    vi.spyOn(Storage.prototype, 'getItem').mockImplementation(() => {
      throw new Error('bloqueado')
    })
    vi.spyOn(Storage.prototype, 'setItem').mockImplementation(() => {
      throw new Error('bloqueado')
    })
    renderWithProviders(<AdminPilotPage />)
    await abrirSesion()
    fireEvent.change(screen.getByLabelText('Clave de envío'), { target: { value: 'otra' } })
    expect(screen.getByLabelText('Clave de envío')).toHaveValue('otra')
    expect(screen.getByLabelText('URL de la aplicación web (Apps Script)')).toHaveValue('')
  })

  it('descarga la fila en JSON', async () => {
    mockedList.mockResolvedValue([terminada])
    const crearUrl = vi.fn(() => 'blob:fila')
    const revocar = vi.fn()
    vi.stubGlobal('URL', { ...URL, createObjectURL: crearUrl, revokeObjectURL: revocar })
    const clic = vi.spyOn(HTMLAnchorElement.prototype, 'click').mockImplementation(() => {})
    try {
      renderWithProviders(<AdminPilotPage />)
      await abrirSesion()
      fireEvent.click(screen.getByRole('button', { name: 'Descargar la sesión (JSON)' }))
      expect(clic).toHaveBeenCalled()
      expect(revocar).toHaveBeenCalledWith('blob:fila')
      const blob = (crearUrl.mock.calls[0] as unknown as [Blob])[0]
      expect(JSON.parse(await blob.text())).toMatchObject({ codigo: 'P01', perfil: 'Gestor' })
    } finally {
      vi.unstubAllGlobals()
    }
  })

  it('borrar pide confirmar, borra la sesión con sus notas y si falla lo dice', async () => {
    mockedList.mockResolvedValue([terminada])
    localStorage.setItem('piloto.anotaciones.ses-1', JSON.stringify({ notas: { T1: 'x' }, incidentes: [] }))
    const confirmar = vi.spyOn(window, 'confirm').mockReturnValueOnce(false).mockReturnValue(true)
    mockedDelete.mockRejectedValueOnce(errorApi(404, { detail: 'No encontrado.' })).mockResolvedValueOnce(undefined)
    renderWithProviders(<AdminPilotPage />)
    await abrirSesion()

    fireEvent.click(screen.getByRole('button', { name: 'Borrar la sesión' }))
    expect(confirmar).toHaveBeenCalledWith('¿Borrar la sesión P01? Se pierden sus tiempos y sus notas.')
    expect(mockedDelete).not.toHaveBeenCalled()

    fireEvent.click(screen.getByRole('button', { name: 'Borrar la sesión' }))
    await waitFor(() => expect(toast.error).toHaveBeenCalledWith('No encontrado.'))

    mockedList.mockResolvedValue([])
    fireEvent.click(screen.getByRole('button', { name: 'Borrar la sesión' }))
    await waitFor(() => expect(toast.success).toHaveBeenCalledWith('Borramos la sesión P01.'))
    expect(mockedDelete).toHaveBeenLastCalledWith('ses-1')
    expect(localStorage.getItem('piloto.anotaciones.ses-1')).toBeNull()
    expect(await screen.findByText('Aún no hay sesiones.')).toBeInTheDocument()
    expect(screen.queryByLabelText('Código de ingreso')).not.toBeInTheDocument()
  })
})
