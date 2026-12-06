import { afterEach, beforeEach, describe, expect, it, vi } from 'vitest'
import { act, fireEvent, screen, waitFor, within } from '@testing-library/react'
import { AxiosError, AxiosHeaders } from 'axios'

import { getPilotParticipant, pilotAction } from '@/api/pilot.api'
import { PilotBanner } from '@/components/pilot/pilot-banner'
import { PilotJoin } from '@/components/pilot/pilot-join'
import { SIN_CONEXION_PILOTO } from '@/hooks/usePilot'
import { escucharRechazos } from '@/pilot/errores'
import type { SesionParticipante } from '@/pilot/guia'
import { useAuthStore } from '@/store/authStore'
import { usePilotStore } from '@/store/pilotStore'
import { makeSesionGuiada, makeTareaGuiada } from '@/test/fixtures'
import { renderWithProviders } from '@/test/render'
import type { User } from '@/types'

vi.mock('@/api/pilot.api', () => ({ getPilotParticipant: vi.fn(), pilotAction: vi.fn() }))
vi.mock('@/pilot/errores', () => ({ escucharRechazos: vi.fn() }))
const mockedVer = vi.mocked(getPilotParticipant)
const mockedAccion = vi.mocked(pilotAction)
const mockedEscuchar = vi.mocked(escucharRechazos)
const dejarDeEscuchar = vi.fn()

function errorApi(status: number, detail?: string) {
  const config = { headers: new AxiosHeaders() }
  return new AxiosError('x', 'ERR', config, null, { status, statusText: '', headers: {}, config, data: detail ? { detail } : null })
}

/** La prueba del participante (Gestor: T1, T4 y T7); `ahora` es la hora del servidor de la respuesta. */
function prueba(cambios: Partial<SesionParticipante> = {}): SesionParticipante {
  const s = makeSesionGuiada({ now: new Date(Date.now()).toISOString() })
  const participante: SesionParticipante = {
    code: s.code,
    profile: s.profile,
    client: s.client,
    linked: s.linked,
    started_at: s.started_at,
    finished_at: s.finished_at,
    current: s.current,
    consented: s.consented,
    answered: s.answered,
    max_helps: s.max_helps,
    now: s.now,
    tasks: s.tasks,
  }
  return { ...participante, ...cambios }
}

const enCurso = (cambios: Partial<SesionParticipante> = {}, hace = 30_000, ayudas = 0) =>
  prueba({
    tasks: [
      makeTareaGuiada({ status: 'en_curso', started_at: new Date(Date.now() - hace).toISOString(), helps: ayudas }),
      makeTareaGuiada({ id: 'T4', name: 'Seguir a un artista y buscar un músico en lenguaje natural', max_seconds: 180 }),
      makeTareaGuiada({ id: 'T7', name: 'Crear un evento a partir de un afiche', max_seconds: 180 }),
    ],
    ...cambios,
  })

const enT4 = () =>
  prueba({
    current: 'T4',
    tasks: [
      makeTareaGuiada({ status: 'terminada', result: 'S' }),
      makeTareaGuiada({ id: 'T4', name: 'Seguir a un artista y buscar un músico en lenguaje natural', status: 'en_curso', started_at: new Date(Date.now()).toISOString() }),
      makeTareaGuiada({ id: 'T7' }),
    ],
  })

function entrarAlPiloto() {
  usePilotStore.setState({ codigo: 'ABC234', busquedas: 0 })
}

describe('franja de la prueba piloto guiada (web)', () => {
  beforeEach(() => {
    vi.clearAllMocks()
    localStorage.clear()
    usePilotStore.setState({ codigo: null, busquedas: 0 })
    useAuthStore.setState({ user: null })
    mockedEscuchar.mockReturnValue(dejarDeEscuchar)
  })
  afterEach(() => vi.useRealTimers())

  it('fuera de una prueba no hay franja', () => {
    renderWithProviders(<PilotBanner />)
    expect(screen.queryByRole('region', { name: 'Prueba piloto' })).not.toBeInTheDocument()
    expect(mockedVer).not.toHaveBeenCalled()
  })

  it('muestra la tarea con su instrucción y «Empezar» arranca el tiempo', async () => {
    vi.useFakeTimers({ shouldAdvanceTime: true })
    entrarAlPiloto()
    mockedVer.mockResolvedValue(prueba())
    renderWithProviders(<PilotBanner />)
    expect(await screen.findByText('Prueba piloto · Tarea 1 de 3')).toBeInTheDocument()
    expect(screen.getByText('Registrarse y verificar la cuenta')).toBeInTheDocument()
    expect(screen.getByText('Cree una cuenta nueva en la aplicación y entre con ella.')).toBeInTheDocument()
    expect(mockedVer).toHaveBeenCalledWith('ABC234')

    mockedAccion.mockResolvedValue(enCurso({}, 0))
    fireEvent.click(screen.getByRole('button', { name: 'Empezar' }))
    expect(await screen.findByText('0:00 de 4:00')).toBeInTheDocument()
    expect(mockedAccion).toHaveBeenCalledWith('ABC234', 'start')
    // La instrucción se oculta para dejar ver la página, y se puede volver a ver
    expect(screen.queryByText('Cree una cuenta nueva en la aplicación y entre con ella.')).not.toBeInTheDocument()
    fireEvent.click(screen.getByRole('button', { name: 'Ver la instrucción' }))
    expect(screen.getByText('Cree una cuenta nueva en la aplicación y entre con ella.')).toBeInTheDocument()
    fireEvent.click(screen.getByRole('button', { name: 'Ocultar la instrucción' }))
    expect(screen.queryByText('Cree una cuenta nueva en la aplicación y entre con ella.')).not.toBeInTheDocument()
    // El reloj avanza solo
    await act(async () => {
      await vi.advanceTimersByTimeAsync(2_000)
    })
    expect(screen.getByText('0:02 de 4:00')).toBeInTheDocument()
  })

  it('los datos de la tarea se ven antes de empezar y, en curso, aunque la instrucción esté oculta (V-0036)', async () => {
    const datos = { items: [{ label: 'Género', value: 'Salsa' }, { label: 'Ciudad', value: 'Pasto' }], notes: [], payment: null, links: [], page: null }
    const conDatos = (estado: 'pendiente' | 'en_curso') =>
      prueba({
        current: 'T4',
        tasks: [
          makeTareaGuiada({ status: 'terminada', result: 'S' }),
          makeTareaGuiada({
            id: 'T4',
            name: 'Seguir a un artista y buscar un músico en lenguaje natural',
            status: estado,
            started_at: estado === 'en_curso' ? new Date(Date.now()).toISOString() : null,
            data: datos,
          }),
          makeTareaGuiada({ id: 'T7' }),
        ],
      })
    entrarAlPiloto()
    mockedVer.mockResolvedValue(conDatos('pendiente'))
    renderWithProviders(<PilotBanner />)
    const caja = await screen.findByRole('region', { name: 'Datos para esta tarea' })
    expect(within(caja).getByText('Salsa')).toBeInTheDocument()

    mockedAccion.mockResolvedValue(conDatos('en_curso'))
    fireEvent.click(screen.getByRole('button', { name: 'Empezar' }))
    expect(await screen.findByRole('button', { name: 'Ver la instrucción' })).toBeInTheDocument()
    expect(within(screen.getByRole('region', { name: 'Datos para esta tarea' })).getByText('Pasto')).toBeInTheDocument()
  })

  it('una tarea sin datos no muestra el recuadro', async () => {
    entrarAlPiloto()
    mockedVer.mockResolvedValue(enCurso())
    renderWithProviders(<PilotBanner />)
    expect(await screen.findByRole('button', { name: 'Ver la instrucción' })).toBeInTheDocument()
    expect(screen.queryByRole('region', { name: 'Datos para esta tarea' })).not.toBeInTheDocument()
  })

  it('mientras corre una tarea comprueba cada 5 s, y deja de hacerlo al terminarla', async () => {
    vi.useFakeTimers({ shouldAdvanceTime: true })
    entrarAlPiloto()
    mockedVer.mockImplementation(async () => enCurso())
    renderWithProviders(<PilotBanner />)
    await screen.findByText('Registrarse y verificar la cuenta')
    await act(async () => {
      await vi.advanceTimersByTimeAsync(10_000)
    })
    expect(mockedVer).toHaveBeenCalledTimes(3)

    // La plataforma detectó la T1: pasa a la T4 y ya no comprueba
    mockedVer.mockImplementation(async () => prueba({ current: 'T4', tasks: [makeTareaGuiada({ status: 'terminada' }), makeTareaGuiada({ id: 'T4' })] }))
    await act(async () => {
      await vi.advanceTimersByTimeAsync(5_000)
    })
    expect(await screen.findByText('Prueba piloto · Tarea 2 de 2')).toBeInTheDocument()
    const llamadas = mockedVer.mock.calls.length
    await act(async () => {
      await vi.advanceTimersByTimeAsync(30_000)
    })
    expect(mockedVer).toHaveBeenCalledTimes(llamadas)
  })

  it('«Necesito ayuda» cuenta, los botones esperan la respuesta y «No pude» pide confirmar', async () => {
    entrarAlPiloto()
    mockedVer.mockResolvedValue(enCurso())
    renderWithProviders(<PilotBanner />)
    await screen.findByText('Registrarse y verificar la cuenta')

    let responder!: (s: SesionParticipante) => void
    mockedAccion.mockReturnValueOnce(new Promise((r) => (responder = r)))
    fireEvent.click(screen.getByRole('button', { name: 'Necesito ayuda' }))
    // Dos toques seguidos no cuentan dos ayudas
    await waitFor(() => expect(screen.getByRole('button', { name: 'Necesito ayuda' })).toBeDisabled())
    fireEvent.click(screen.getByRole('button', { name: 'Necesito ayuda' }))
    await act(async () => responder(enCurso({}, 30_000, 1)))
    expect(await screen.findByRole('button', { name: 'Necesito ayuda (1)' })).toBeEnabled()
    expect(mockedAccion).toHaveBeenCalledTimes(1)
    expect(mockedAccion).toHaveBeenCalledWith('ABC234', 'help')

    fireEvent.click(screen.getByRole('button', { name: 'No pude' }))
    expect(screen.getByText('¿Pasar a la siguiente tarea?')).toBeInTheDocument()
    fireEvent.click(screen.getByRole('button', { name: 'Seguir intentando' }))
    expect(screen.queryByText('¿Pasar a la siguiente tarea?')).not.toBeInTheDocument()

    fireEvent.click(screen.getByRole('button', { name: 'No pude' }))
    mockedAccion.mockResolvedValueOnce(prueba({ current: 'T4', tasks: [makeTareaGuiada({ status: 'no_pudo', result: 'N' }), makeTareaGuiada({ id: 'T4' })] }))
    fireEvent.click(screen.getByRole('button', { name: 'Sí, no pude' }))
    expect(await screen.findByText('Prueba piloto · Tarea 2 de 2')).toBeInTheDocument()
    expect(mockedAccion).toHaveBeenLastCalledWith('ABC234', 'give-up')
    // La tarea nueva empieza sin la confirmación de la anterior
    expect(screen.queryByText('¿Pasar a la siguiente tarea?')).not.toBeInTheDocument()
    expect(screen.getByRole('button', { name: 'Empezar' })).toBeInTheDocument()
  })

  it('6-dic: «Tarea finalizada, siguiente» revisa lo hecho y, si se cumplió, pasa a la siguiente', async () => {
    entrarAlPiloto()
    mockedVer.mockResolvedValue(enCurso())
    renderWithProviders(<PilotBanner />)
    await screen.findByText('Registrarse y verificar la cuenta')
    mockedAccion.mockResolvedValue(prueba({ current: 'T4', tasks: [makeTareaGuiada({ status: 'terminada', result: 'S' }), makeTareaGuiada({ id: 'T4' })] }))
    fireEvent.click(screen.getByRole('button', { name: 'Tarea finalizada, siguiente' }))
    expect(await screen.findByText('Prueba piloto · Tarea 2 de 2')).toBeInTheDocument()
    expect(mockedAccion).toHaveBeenCalledWith('ABC234', 'finish')
    expect(screen.getByRole('button', { name: 'Empezar' })).toBeInTheDocument()
  })

  it('6-dic: si la plataforma no encuentra la tarea hecha, dice qué falta y deja seguir intentando o pasar', async () => {
    entrarAlPiloto()
    mockedVer.mockResolvedValue(enCurso())
    renderWithProviders(<PilotBanner />)
    await screen.findByText('Registrarse y verificar la cuenta')
    mockedAccion.mockRejectedValueOnce(errorApi(409, 'Todavía no vemos la tarea terminada. La cuenta todavía no está verificada.'))
    fireEvent.click(screen.getByRole('button', { name: 'Tarea finalizada, siguiente' }))
    expect(await screen.findByRole('alert')).toHaveTextContent('La cuenta todavía no está verificada.')
    expect(screen.getByText('¿Pasar a la siguiente tarea?')).toBeInTheDocument()

    // Seguir intentando vuelve a los botones
    fireEvent.click(screen.getByRole('button', { name: 'Seguir intentando' }))
    expect(screen.getByRole('button', { name: 'Tarea finalizada, siguiente' })).toBeInTheDocument()

    // Pasar a la siguiente la deja como «No pude»
    mockedAccion.mockRejectedValueOnce(errorApi(409, 'Todavía no vemos la tarea terminada. La cuenta todavía no está verificada.'))
    fireEvent.click(screen.getByRole('button', { name: 'Tarea finalizada, siguiente' }))
    mockedAccion.mockResolvedValue(prueba({ current: 'T4', tasks: [makeTareaGuiada({ status: 'no_pudo', result: 'N' }), makeTareaGuiada({ id: 'T4' })] }))
    fireEvent.click(await screen.findByRole('button', { name: 'Pasar a la siguiente' }))
    expect(await screen.findByText('Prueba piloto · Tarea 2 de 2')).toBeInTheDocument()
    expect(mockedAccion).toHaveBeenLastCalledWith('ABC234', 'give-up')
  })

  it('pasado el máximo avisa que se acabó el tiempo', async () => {
    entrarAlPiloto()
    mockedVer.mockResolvedValue(enCurso({}, 300_000))
    renderWithProviders(<PilotBanner />)
    expect(await screen.findByText('Se acabó el tiempo')).toBeInTheDocument()
  })

  it('un error muestra el motivo del backend o, sin él, que no hay conexión; al acertar se va', async () => {
    entrarAlPiloto()
    mockedVer.mockResolvedValue(enCurso())
    renderWithProviders(<PilotBanner />)
    await screen.findByText('Registrarse y verificar la cuenta')
    mockedAccion.mockRejectedValueOnce(errorApi(409, 'Ya hay una tarea en curso.'))
    fireEvent.click(screen.getByRole('button', { name: 'Necesito ayuda' }))
    expect(await screen.findByRole('alert')).toHaveTextContent('Ya hay una tarea en curso.')
    mockedAccion.mockRejectedValueOnce(errorApi(503))
    fireEvent.click(screen.getByRole('button', { name: 'Necesito ayuda' }))
    await waitFor(() => expect(screen.getByRole('alert')).toHaveTextContent(SIN_CONEXION_PILOTO))
    mockedAccion.mockResolvedValueOnce(enCurso({}, 30_000, 1))
    fireEvent.click(screen.getByRole('button', { name: 'Necesito ayuda' }))
    await waitFor(() => expect(screen.queryByRole('alert')).not.toBeInTheDocument())
  })

  it('sin el consentimiento firmado, lleva a leerlo y firmarlo antes de la T1', async () => {
    entrarAlPiloto()
    mockedVer.mockResolvedValue(prueba({ consented: false }))
    renderWithProviders(<PilotBanner />)
    expect(await screen.findByText('Antes de empezar, lea y firme el consentimiento informado.')).toBeInTheDocument()
    expect(screen.getByText('Prueba piloto P01')).toBeInTheDocument()
    expect(screen.queryByRole('button', { name: 'Empezar' })).not.toBeInTheDocument()
    fireEvent.click(screen.getByRole('link', { name: 'Leer y firmar' }))
    expect(screen.getByTestId('location')).toHaveTextContent('/piloto/consentimiento')
  })

  it('al terminar las tareas lleva al cuestionario', async () => {
    entrarAlPiloto()
    mockedVer.mockResolvedValue(prueba({ current: null, finished_at: new Date().toISOString() }))
    renderWithProviders(<PilotBanner />)
    expect(await screen.findByText('Terminaste las tareas. Ahora responde el cuestionario: son unos minutos.')).toBeInTheDocument()
    fireEvent.click(screen.getByRole('link', { name: 'Responder el cuestionario' }))
    expect(screen.getByTestId('location')).toHaveTextContent('/piloto/cuestionario')
  })

  it('con el cuestionario respondido agradece y deja salir del modo piloto', async () => {
    entrarAlPiloto()
    mockedVer.mockResolvedValue(prueba({ current: null, finished_at: new Date().toISOString(), answered: true }))
    renderWithProviders(<PilotBanner />)
    expect(await screen.findByText('Prueba piloto P01')).toBeInTheDocument()
    expect(screen.getByText('Terminaste la prueba. ¡Gracias por participar!')).toBeInTheDocument()
    fireEvent.click(screen.getByRole('button', { name: 'Salir del modo piloto' }))
    expect(usePilotStore.getState().codigo).toBeNull()
    expect(screen.queryByRole('region', { name: 'Prueba piloto' })).not.toBeInTheDocument()
  })

  it('si el código venció o la sesión se borró, sale del modo piloto', async () => {
    entrarAlPiloto()
    mockedVer.mockRejectedValue(errorApi(404, 'El código de la prueba no es válido o ya venció.'))
    renderWithProviders(<PilotBanner />)
    await waitFor(() => expect(usePilotStore.getState().codigo).toBeNull())
  })

  it('sin red al cargar conserva el código para seguir después', async () => {
    entrarAlPiloto()
    mockedVer.mockRejectedValue(errorApi(503))
    renderWithProviders(<PilotBanner />)
    await waitFor(() => expect(mockedVer).toHaveBeenCalled())
    expect(usePilotStore.getState().codigo).toBe('ABC234')
  })

  it('con una sesión iniciada enlaza la prueba a esa cuenta una sola vez', async () => {
    entrarAlPiloto()
    useAuthStore.setState({ user: { id: 7 } as unknown as User })
    mockedVer.mockResolvedValue(prueba())
    mockedAccion.mockResolvedValue(prueba({ linked: true }))
    renderWithProviders(<PilotBanner />)
    await waitFor(() => expect(mockedAccion).toHaveBeenCalledWith('ABC234', 'link'))
    await screen.findByText('Prueba piloto · Tarea 1 de 3')
    expect(mockedAccion).toHaveBeenCalledTimes(1)
  })

  it('6-dic: si entra otra cuenta (un computador compartido), la prueba pasa a ella aunque ya estuviera enlazada', async () => {
    entrarAlPiloto()
    // La cuenta de la persona anterior seguía abierta: la prueba quedó a su nombre
    useAuthStore.setState({ user: { id: 'anterior' } as unknown as User })
    mockedVer.mockResolvedValue(enCurso({ linked: true }))
    mockedAccion.mockResolvedValue(enCurso({ linked: true }))
    renderWithProviders(<PilotBanner />)
    await waitFor(() => expect(mockedAccion).toHaveBeenCalledTimes(1))

    // La participante sale, crea su cuenta y entra con ella: la prueba se enlaza otra vez, y la plataforma ya puede
    // dar la T1 por terminada y pasar a la siguiente
    act(() => useAuthStore.setState({ user: null }))
    mockedAccion.mockResolvedValue(prueba({ linked: true, current: 'T4', tasks: [makeTareaGuiada({ status: 'terminada' }), makeTareaGuiada({ id: 'T4' })] }))
    act(() => useAuthStore.setState({ user: { id: 'nueva' } as unknown as User }))
    await waitFor(() => expect(mockedAccion).toHaveBeenCalledTimes(2))
    expect(mockedAccion).toHaveBeenLastCalledWith('ABC234', 'link')
    expect(await screen.findByText('Prueba piloto · Tarea 2 de 2')).toBeInTheDocument()
    expect(screen.getByRole('button', { name: 'Empezar' })).toBeInTheDocument()
  })

  it('si enlazar falla sin conexión lo intenta con la siguiente consulta; si el backend lo rechaza, no insiste', async () => {
    vi.useFakeTimers({ shouldAdvanceTime: true })
    entrarAlPiloto()
    useAuthStore.setState({ user: { id: 7 } as unknown as User })
    mockedVer.mockImplementation(async () => enCurso())
    mockedAccion.mockRejectedValueOnce(new AxiosError('Network Error'))
    renderWithProviders(<PilotBanner />)
    expect(await screen.findByRole('alert')).toHaveTextContent(SIN_CONEXION_PILOTO)
    mockedAccion.mockRejectedValue(errorApi(409, 'Esta prueba ya está enlazada a otra cuenta.'))
    await act(async () => {
      await vi.advanceTimersByTimeAsync(5_000)
    })
    expect(mockedAccion).toHaveBeenCalledTimes(2)
    expect(await screen.findByRole('alert')).toHaveTextContent('Esta prueba ya está enlazada a otra cuenta.')
    await act(async () => {
      await vi.advanceTimersByTimeAsync(15_000)
    })
    expect(mockedAccion).toHaveBeenCalledTimes(2)
  })

  it('un dato rechazado durante la tarea cuenta como error; fuera de una tarea no se escucha', async () => {
    entrarAlPiloto()
    mockedVer.mockResolvedValue(prueba())
    const { queryClient } = renderWithProviders(<PilotBanner />)
    await screen.findByText('Prueba piloto · Tarea 1 de 3')
    expect(mockedEscuchar).not.toHaveBeenCalled()

    act(() => queryClient.setQueryData(['pilot', 'ABC234'], enCurso()))
    await waitFor(() => expect(mockedEscuchar).toHaveBeenCalledTimes(1))
    mockedAccion.mockResolvedValue(enCurso())
    act(() => mockedEscuchar.mock.calls[0][0]())
    await waitFor(() => expect(mockedAccion).toHaveBeenCalledWith('ABC234', 'error'))

    act(() => queryClient.setQueryData(['pilot', 'ABC234'], prueba({ current: 'T4', tasks: [makeTareaGuiada({ status: 'terminada' }), makeTareaGuiada({ id: 'T4' })] })))
    await waitFor(() => expect(dejarDeEscuchar).toHaveBeenCalled())
  })

  it('una búsqueda de músicos con resultados cuenta para la T4 solo si está en curso', async () => {
    entrarAlPiloto()
    mockedVer.mockResolvedValue(enCurso())
    const { queryClient } = renderWithProviders(<PilotBanner />)
    await screen.findByText('Registrarse y verificar la cuenta')
    act(() => usePilotStore.getState().marcarBusqueda())
    expect(mockedAccion).not.toHaveBeenCalled()

    mockedAccion.mockResolvedValue(enT4())
    act(() => queryClient.setQueryData(['pilot', 'ABC234'], enT4()))
    await screen.findByText('Prueba piloto · Tarea 2 de 3')
    expect(mockedAccion).not.toHaveBeenCalled()
    act(() => usePilotStore.getState().marcarBusqueda())
    await waitFor(() => expect(mockedAccion).toHaveBeenCalledWith('ABC234', 'search'))
  })
})

describe('«Vengo a la prueba piloto» (web)', () => {
  beforeEach(() => {
    vi.clearAllMocks()
    usePilotStore.setState({ codigo: null, busquedas: 0 })
  })

  it('pide el código, muestra por qué no sirve y con el correcto entra a la prueba', async () => {
    renderWithProviders(<PilotJoin />)
    fireEvent.click(screen.getByRole('button', { name: 'Vengo a la prueba piloto' }))
    expect(screen.getByText('Te lo da quien te acompaña.')).toBeInTheDocument()
    expect(screen.getByRole('button', { name: 'Entrar' })).toBeDisabled()

    mockedVer.mockRejectedValueOnce(errorApi(404, 'El código de la prueba no es válido o ya venció. Pídele uno nuevo a quien te acompaña.'))
    fireEvent.change(screen.getByLabelText('Código de la prueba'), { target: { value: ' zzzzzz ' } })
    fireEvent.click(screen.getByRole('button', { name: 'Entrar' }))
    expect(await screen.findByText('El código de la prueba no es válido o ya venció. Pídele uno nuevo a quien te acompaña.')).toBeInTheDocument()
    expect(mockedVer).toHaveBeenCalledWith('ZZZZZZ')

    mockedVer.mockRejectedValueOnce(new Error('Network Error'))
    fireEvent.click(screen.getByRole('button', { name: 'Entrar' }))
    expect(await screen.findByText(SIN_CONEXION_PILOTO)).toBeInTheDocument()

    mockedVer.mockResolvedValueOnce(prueba())
    fireEvent.change(screen.getByLabelText('Código de la prueba'), { target: { value: 'abc234' } })
    fireEvent.click(screen.getByRole('button', { name: 'Entrar' }))
    await waitFor(() => expect(usePilotStore.getState().codigo).toBe('ABC234'))
    // Ya dentro de la prueba, el botón se va; con el consentimiento ya firmado se queda en la página
    expect(screen.queryByRole('button', { name: 'Vengo a la prueba piloto' })).not.toBeInTheDocument()
    expect(screen.getByTestId('location')).toHaveTextContent('/')
    expect(screen.getByTestId('location')).not.toHaveTextContent('piloto')
  })

  it('con el código, si falta el consentimiento, lleva a firmarlo', async () => {
    renderWithProviders(<PilotJoin />)
    fireEvent.click(screen.getByRole('button', { name: 'Vengo a la prueba piloto' }))
    mockedVer.mockResolvedValueOnce(prueba({ consented: false }))
    fireEvent.change(screen.getByLabelText('Código de la prueba'), { target: { value: 'ABC234' } })
    fireEvent.click(screen.getByRole('button', { name: 'Entrar' }))
    await waitFor(() => expect(screen.getByTestId('location')).toHaveTextContent('/piloto/consentimiento'))
  })

  it('Cancelar cierra el diálogo y olvida el error', async () => {
    renderWithProviders(<PilotJoin />)
    fireEvent.click(screen.getByRole('button', { name: 'Vengo a la prueba piloto' }))
    mockedVer.mockRejectedValueOnce(errorApi(404, 'El código de la prueba no es válido o ya venció.'))
    fireEvent.change(screen.getByLabelText('Código de la prueba'), { target: { value: 'ZZZZZZ' } })
    fireEvent.click(screen.getByRole('button', { name: 'Entrar' }))
    await screen.findByText('El código de la prueba no es válido o ya venció.')
    fireEvent.click(screen.getByRole('button', { name: 'Cancelar' }))
    expect(screen.queryByRole('alertdialog')).not.toBeInTheDocument()
    fireEvent.click(screen.getByRole('button', { name: 'Vengo a la prueba piloto' }))
    expect(screen.queryByText('El código de la prueba no es válido o ya venció.')).not.toBeInTheDocument()
  })
})
