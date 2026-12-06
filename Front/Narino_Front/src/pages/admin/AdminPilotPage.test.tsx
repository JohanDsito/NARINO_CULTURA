import { afterEach, beforeEach, describe, expect, it, vi } from 'vitest'
import { act, fireEvent, screen, waitFor, within } from '@testing-library/react'
import { AxiosError, AxiosHeaders } from 'axios'
import { toast } from 'sonner'

import {
  addPilotIncident,
  createPilotSession,
  createPilotTestAuction,
  getPilotOptions,
  deletePilotIncident,
  deletePilotSession,
  downloadPilotPdf,
  downloadPilotResults,
  erasePilotPersonalData,
  getPilotSession,
  getPilotSessions,
  savePilotNote,
  type OpcionesPiloto,
} from '@/api/pilot.api'
import AdminPilotPage from '@/pages/admin/AdminPilotPage'
import { makeRespuestaGuiada, makeSesionGuiada, makeTareaGuiada } from '@/test/fixtures'
import { renderWithProviders } from '@/test/render'

vi.mock('@/api/pilot.api', () => ({
  getPilotSessions: vi.fn(),
  getPilotSession: vi.fn(),
  createPilotSession: vi.fn(),
  createPilotTestAuction: vi.fn(),
  getPilotOptions: vi.fn(),
  deletePilotSession: vi.fn(),
  savePilotNote: vi.fn(),
  addPilotIncident: vi.fn(),
  deletePilotIncident: vi.fn(),
  downloadPilotPdf: vi.fn(),
  downloadPilotResults: vi.fn(),
  erasePilotPersonalData: vi.fn(),
}))
vi.mock('sonner', () => ({ toast: { success: vi.fn(), error: vi.fn() } }))
const mockedList = vi.mocked(getPilotSessions)
const mockedDetail = vi.mocked(getPilotSession)
const mockedCreate = vi.mocked(createPilotSession)
const mockedOptions = vi.mocked(getPilotOptions)
const mockedTestAuction = vi.mocked(createPilotTestAuction)
const mockedDelete = vi.mocked(deletePilotSession)
const mockedNote = vi.mocked(savePilotNote)
const mockedAddIncident = vi.mocked(addPilotIncident)
const mockedDeleteIncident = vi.mocked(deletePilotIncident)
const mockedPdf = vi.mocked(downloadPilotPdf)
const mockedResults = vi.mocked(downloadPilotResults)
const mockedErase = vi.mocked(erasePilotPersonalData)

/** Un error de DRF con su cuerpo, como lo devuelve axios. */
function errorApi(status: number, data: unknown) {
  const config = { headers: new AxiosHeaders() }
  return new AxiosError('error', String(status), config, null, { status, statusText: '', headers: {}, config, data })
}

const QR = 'data:image/svg+xml;charset=utf-8,%3Csvg%20xmlns%3D%27http%3A%2F%2Fwww.w3.org%2F2000%2Fsvg%27%3E%3C%2Fsvg%3E'
const conEnlace = (s = makeSesionGuiada()) => ({ ...s, link_url: `https://narinocultura.uk/piloto/${s.link_token}`, qr_data_uri: QR })

const terminada = makeSesionGuiada({
  participant_email: 'p01@test.com',
  linked: true,
  link_used: true,
  started_at: '2026-12-02T14:55:00Z',
  finished_at: '2026-12-02T15:20:00Z',
  current: null,
  answered: true,
  response: makeRespuestaGuiada(),
  incidents: [{ id: 'inc-1', task: 'T4', module: 'Búsqueda y música', what: 'no encontró la búsqueda', severity: 2 }],
  tasks: [
    makeTareaGuiada({ status: 'terminada', seconds: 95, result: 'A', helps: 1, errors: 2, detail: 'Cuenta verificada y sesión iniciada.', note: 'dudó' }),
    makeTareaGuiada({ id: 'T4', status: 'no_pudo', seconds: 180, result: 'N', helps: 3 }),
    makeTareaGuiada({ id: 'T7', status: 'terminada', seconds: 61, result: 'S' }),
  ],
})

async function abrirSesion(codigo = 'P01') {
  fireEvent.click(await screen.findByRole('button', { name: new RegExp(`^${codigo} ·`) }))
}

const tarea = (id: string) => screen.getByRole('listitem', { name: new RegExp(`^${id}:`) })

const OPCIONES: OpcionesPiloto = {
  defaults: { genre: 'Salsa', city: 'Pasto', artwork: null, auction: 'sub-1' },
  genres: ['Rock', 'Salsa'],
  cities: ['Ipiales', 'Pasto'],
  auctions: [{ id: 'sub-1', title: 'Ruana de lana' }],
  artworks: [{ id: 'obra-1', title: 'Cuy de barro', price: '$410.000' }],
}

describe('AdminPilotPage («Monitoreo del piloto», prueba guiada)', () => {
  beforeEach(() => {
    vi.clearAllMocks()
    mockedDetail.mockImplementation(async (id) => conEnlace(makeSesionGuiada({ id })))
    // Mientras las opciones cargan, la sesión se crea solo con el perfil y el cliente
    mockedOptions.mockReturnValue(new Promise(() => {}))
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

  it('sin las opciones, crea la sesión solo con el perfil y el cliente, y la abre con el QR, el enlace y el código de respaldo', async () => {
    mockedList.mockResolvedValue([])
    const nueva = makeSesionGuiada({ id: 'ses-9', code: 'P02', profile: 'Comprador', client: 'Web', join_code: 'XK7M2P', consented: false })
    mockedCreate.mockResolvedValue(conEnlace(nueva))
    mockedDetail.mockResolvedValue(conEnlace(nueva))
    renderWithProviders(<AdminPilotPage />)
    await screen.findByText('Aún no hay sesiones.')
    // Ya no se escriben el código ni el observador
    expect(screen.queryByLabelText('Código del participante')).not.toBeInTheDocument()
    expect(screen.queryByLabelText('Observador')).not.toBeInTheDocument()

    fireEvent.change(screen.getByLabelText('Perfil'), { target: { value: 'Comprador' } })
    fireEvent.change(screen.getByLabelText('Cliente que usará'), { target: { value: 'Web' } })
    mockedList.mockResolvedValue([nueva])
    fireEvent.click(screen.getByRole('button', { name: 'Crear la sesión' }))

    await waitFor(() => expect(mockedCreate).toHaveBeenCalledWith({ profile: 'Comprador', client: 'Web' }))
    expect(await screen.findByRole('img', { name: 'QR para entrar a la sesión P02' })).toHaveAttribute('src', QR)
    expect(screen.getByText('https://narinocultura.uk/piloto/tok-1')).toBeInTheDocument()
    expect(screen.getByLabelText('Código de ingreso')).toHaveTextContent('XK7M2P')
    expect(screen.getByText('¿No funciona el QR?')).toBeInTheDocument()
    expect(screen.getByText('Esperando el consentimiento · Observa Valery Rosero')).toBeInTheDocument()
    expect(screen.getByRole('button', { name: /^P02 ·/ })).toHaveAttribute('aria-pressed', 'true')
  })

  it('con las opciones, propone los datos de las tareas por defecto y manda los que se eligen (V-0036)', async () => {
    mockedList.mockResolvedValue([])
    mockedOptions.mockResolvedValue(OPCIONES)
    mockedCreate.mockResolvedValue(conEnlace(makeSesionGuiada()))
    renderWithProviders(<AdminPilotPage />)
    expect(await screen.findByLabelText('Género que busca (T4)')).toHaveValue('Salsa')
    expect(screen.getByLabelText('Ciudad que busca (T4)')).toHaveValue('Pasto')
    // El creador no compra ni puja: no elige obra ni subasta, y no se mandan
    expect(screen.queryByLabelText('Obra que compra (T5)')).not.toBeInTheDocument()
    expect(screen.queryByLabelText('Subasta de prueba (T6)')).not.toBeInTheDocument()
    fireEvent.click(screen.getByRole('button', { name: 'Crear la sesión' }))
    await waitFor(() =>
      expect(mockedCreate).toHaveBeenCalledWith({
        profile: 'Creador',
        client: 'App Android',
        genre: 'Salsa',
        city: 'Pasto',
        artwork: '',
        auction: '',
      }),
    )

    fireEvent.change(screen.getByLabelText('Perfil'), { target: { value: 'Comprador' } })
    // Sin obra por defecto, la obra se elige: no hay «Ninguna»
    expect(screen.getByLabelText('Obra que compra (T5)')).toHaveValue('')
    expect(screen.getByRole('option', { name: 'Elige una obra de prueba' })).toBeDisabled()
    expect(screen.getByText('Solo obras de prueba del piloto. Al crear la sesión vuelve a estar a la venta.')).toBeInTheDocument()
    expect(screen.getByLabelText('Subasta de prueba (T6)')).toHaveValue('sub-1')
    fireEvent.change(screen.getByLabelText('Género que busca (T4)'), { target: { value: 'Rock' } })
    fireEvent.change(screen.getByLabelText('Ciudad que busca (T4)'), { target: { value: 'Ipiales' } })
    fireEvent.change(screen.getByLabelText('Obra que compra (T5)'), { target: { value: 'obra-1' } })
    fireEvent.change(screen.getByLabelText('Subasta de prueba (T6)'), { target: { value: '' } })
    expect(screen.getByRole('option', { name: 'Cuy de barro · $410.000' })).toBeInTheDocument()
    expect(screen.queryByRole('option', { name: 'Elige una obra de prueba' })).not.toBeInTheDocument()
    fireEvent.click(screen.getByRole('button', { name: 'Crear la sesión' }))
    await waitFor(() =>
      expect(mockedCreate).toHaveBeenLastCalledWith({
        profile: 'Comprador',
        client: 'App Android',
        genre: 'Rock',
        city: 'Ipiales',
        artwork: 'obra-1',
        auction: '',
      }),
    )
  })

  it('sin obras de prueba lleva a marcarlas en «Obras», y el error del backend sale en el campo', async () => {
    mockedList.mockResolvedValue([])
    mockedOptions.mockResolvedValue({ ...OPCIONES, artworks: [] })
    const error = 'Elige la obra de prueba que va a comprar. Si no hay ninguna, márcala en «Obras» del panel.'
    mockedCreate.mockRejectedValueOnce(errorApi(400, { artwork: error }))
    renderWithProviders(<AdminPilotPage />)
    fireEvent.change(await screen.findByLabelText('Perfil'), { target: { value: 'Comprador' } })
    expect(screen.getByText(/No hay obras de prueba del piloto: márcalas en/)).toBeInTheDocument()
    expect(screen.getByRole('link', { name: 'Obras' })).toHaveAttribute('href', '/admin/artworks')
    fireEvent.click(screen.getByRole('button', { name: 'Crear la sesión' }))
    expect(await screen.findByText(error)).toBeInTheDocument()
    expect(screen.queryByRole('alert')).not.toBeInTheDocument()
  })

  it('sin subastas de prueba, la consola abre una con otra obra de prueba y la deja elegida (5-dic)', async () => {
    mockedList.mockResolvedValue([])
    const sinSubasta = { ...OPCIONES, defaults: { ...OPCIONES.defaults, artwork: 'obra-1', auction: null }, auctions: [] }
    mockedOptions.mockResolvedValueOnce(sinSubasta).mockResolvedValue({
      ...sinSubasta,
      auctions: [{ id: 'sub-9', title: 'Máscara de prueba' }],
    })
    mockedTestAuction.mockResolvedValueOnce({ id: 'sub-9', title: 'Máscara de prueba' })
    renderWithProviders(<AdminPilotPage />)
    fireEvent.change(await screen.findByLabelText('Perfil'), { target: { value: 'Comprador' } })
    expect(await screen.findByLabelText('Subasta de prueba (T6)')).toHaveValue('')
    expect(
      screen.getByText('Solo subastas de obras de prueba: las pujas del piloto no caen en obras reales.'),
    ).toBeInTheDocument()

    fireEvent.click(screen.getByRole('button', { name: 'Crear una subasta de prueba' }))
    // No usa la obra que se compra en la T5
    await waitFor(() => expect(mockedTestAuction).toHaveBeenCalledWith('obra-1'))
    await waitFor(() => expect(screen.getByLabelText('Subasta de prueba (T6)')).toHaveValue('sub-9'))
  })

  it('si no hay obra de prueba libre para la subasta, dice qué hacer', async () => {
    const sinObra = 'No hay ninguna obra de prueba libre para la subasta: marca otra obra como de prueba en «Obras» del panel.'
    mockedList.mockResolvedValue([])
    mockedOptions.mockResolvedValue({ ...OPCIONES, defaults: { ...OPCIONES.defaults, auction: null }, auctions: [] })
    let soltar: (e: unknown) => void = () => {}
    mockedTestAuction.mockReturnValueOnce(new Promise((_, rechazar) => (soltar = rechazar)))
    renderWithProviders(<AdminPilotPage />)
    fireEvent.change(await screen.findByLabelText('Perfil'), { target: { value: 'Más de uno' } })
    fireEvent.click(await screen.findByRole('button', { name: 'Crear una subasta de prueba' }))
    expect(await screen.findByRole('button', { name: 'Creando la subasta…' })).toBeDisabled()
    expect(mockedTestAuction).toHaveBeenCalledWith('')
    soltar(errorApi(400, { detail: sinObra }))
    expect(await screen.findByText(sinObra)).toBeInTheDocument()
  })

  it('un fallo de red al abrir la subasta también se avisa', async () => {
    mockedList.mockResolvedValue([])
    mockedOptions.mockResolvedValue({ ...OPCIONES, defaults: { ...OPCIONES.defaults, auction: null }, auctions: [] })
    mockedTestAuction.mockRejectedValueOnce(new Error('Sin conexión con el servidor'))
    renderWithProviders(<AdminPilotPage />)
    fireEvent.change(await screen.findByLabelText('Perfil'), { target: { value: 'Comprador' } })
    fireEvent.click(await screen.findByRole('button', { name: 'Crear una subasta de prueba' }))
    expect(await screen.findByText('Sin conexión con el servidor')).toBeInTheDocument()
  })

  it('una subasta que ya no está activa se avisa en su campo, sin error general', async () => {
    mockedList.mockResolvedValue([])
    mockedOptions.mockResolvedValue({ ...OPCIONES, defaults: { ...OPCIONES.defaults, auction: null } })
    mockedCreate.mockRejectedValueOnce(errorApi(400, { auction: 'Esa subasta ya no está activa: elige otra.' }))
    renderWithProviders(<AdminPilotPage />)
    fireEvent.change(await screen.findByLabelText('Perfil'), { target: { value: 'Más de uno' } })
    expect(await screen.findByLabelText('Subasta de prueba (T6)')).toHaveValue('')
    fireEvent.click(screen.getByRole('button', { name: 'Crear la sesión' }))
    expect(await screen.findByText('Esa subasta ya no está activa: elige otra.')).toBeInTheDocument()
    expect(screen.queryByRole('alert')).not.toBeInTheDocument()
  })

  it('la sesión muestra sus avisos: la subasta u obra que dejaron de servir', async () => {
    const aviso = 'La subasta «Ruana de lana» ya no sirve para el piloto: crea otra sesión con una subasta de prueba activa.'
    mockedList.mockResolvedValue([makeSesionGuiada({ warnings: [aviso] })])
    mockedDetail.mockResolvedValue(conEnlace(makeSesionGuiada({ warnings: [aviso] })))
    renderWithProviders(<AdminPilotPage />)
    await abrirSesion()
    expect(within(await screen.findByRole('list', { name: 'Avisos de la sesión' })).getByText(aviso)).toBeInTheDocument()
  })

  it('mientras crea lo dice; el QR tarda un momento en llegar', async () => {
    mockedList.mockReturnValue(new Promise(() => {}))
    let responder!: (s: ReturnType<typeof makeSesionGuiada>) => void
    mockedCreate.mockReturnValue(new Promise((r) => (responder = r)))
    mockedDetail.mockReturnValue(new Promise(() => {}))
    renderWithProviders(<AdminPilotPage />)
    fireEvent.click(screen.getByRole('button', { name: 'Crear la sesión' }))
    expect(await screen.findByRole('button', { name: 'Creando…' })).toBeDisabled()
    await act(async () => responder(makeSesionGuiada({ id: 'ses-3', code: 'P03', join_code: 'QWE789' })))
    expect(await screen.findByText('Cargando el QR…')).toBeInTheDocument()
    expect(screen.getByLabelText('Código de ingreso')).toHaveTextContent('QWE789')
  })

  it('muestra el error del perfil en su campo, y si no quedan códigos o no hay red, un error general', async () => {
    mockedList.mockResolvedValue([])
    mockedCreate.mockRejectedValueOnce(errorApi(400, { profile: 'Elige el perfil del participante.' }))
    renderWithProviders(<AdminPilotPage />)
    await screen.findByText('Aún no hay sesiones.')
    fireEvent.click(screen.getByRole('button', { name: 'Crear la sesión' }))
    expect(await screen.findByText('Elige el perfil del participante.')).toBeInTheDocument()
    expect(screen.queryByRole('alert')).not.toBeInTheDocument()

    mockedCreate.mockRejectedValueOnce(errorApi(400, { code: 'Ya se usaron los 99 códigos de participante.' }))
    fireEvent.click(screen.getByRole('button', { name: 'Crear la sesión' }))
    expect(await screen.findByRole('alert')).toHaveTextContent('Ya se usaron los 99 códigos de participante.')

    mockedCreate.mockRejectedValueOnce(new Error('Network Error'))
    fireEvent.click(screen.getByRole('button', { name: 'Crear la sesión' }))
    await waitFor(() => expect(screen.getByRole('alert')).toHaveTextContent('Network Error'))
  })

  it('copia el enlace para mandarlo por WhatsApp, y si el navegador no deja, lo dice', async () => {
    mockedList.mockResolvedValue([makeSesionGuiada()])
    const escribir = vi.fn().mockResolvedValueOnce(undefined).mockRejectedValueOnce(new Error('sin permiso'))
    Object.defineProperty(navigator, 'clipboard', { value: { writeText: escribir }, configurable: true })
    renderWithProviders(<AdminPilotPage />)
    await abrirSesion()
    fireEvent.click(await screen.findByRole('button', { name: 'Copiar enlace' }))
    await waitFor(() => expect(toast.success).toHaveBeenCalledWith('Copiamos el enlace. Mándaselo al participante: sirve una sola vez.'))
    expect(escribir).toHaveBeenCalledWith('https://narinocultura.uk/piloto/tok-1')
    fireEvent.click(screen.getByRole('button', { name: 'Copiar enlace' }))
    await waitFor(() => expect(toast.error).toHaveBeenCalledWith('No se pudo copiar. Selecciona el enlace y cópialo a mano.'))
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

  it('la nota de cada tarea se guarda en la base al salir del campo, solo si cambió', async () => {
    mockedList.mockResolvedValue([terminada])
    mockedNote.mockResolvedValueOnce(undefined).mockRejectedValueOnce(errorApi(400, { note: 'Usa máximo 1000 caracteres.' }))
    renderWithProviders(<AdminPilotPage />)
    await abrirSesion()
    expect(screen.getByText('El participante ya entró con el enlace.')).toBeInTheDocument()
    expect(screen.getByText('Cuenta: p01@test.com')).toBeInTheDocument()
    expect(within(tarea('T1')).getByText('Cuenta verificada y sesión iniciada.')).toBeInTheDocument()
    expect(within(tarea('T4')).getByLabelText('Resultado de T4')).toHaveTextContent('Resultado: N')

    const nota = within(tarea('T1')).getByLabelText('Qué pasó en T1')
    expect(nota).toHaveValue('dudó')
    fireEvent.blur(nota)
    expect(mockedNote).not.toHaveBeenCalled()
    fireEvent.change(nota, { target: { value: ' buscó el botón ' } })
    fireEvent.blur(nota)
    await waitFor(() => expect(mockedNote).toHaveBeenCalledWith('ses-1', 'T1', 'buscó el botón'))

    const otra = within(tarea('T4')).getByLabelText('Qué pasó en T4')
    expect(otra).toHaveValue('')
    fireEvent.change(otra, { target: { value: 'x' } })
    fireEvent.blur(otra)
    await waitFor(() => expect(toast.error).toHaveBeenCalledWith('Usa máximo 1000 caracteres.'))
  })

  it('los incidentes se anotan y se quitan en la base; pueden no ser de una tarea', async () => {
    mockedList.mockResolvedValue([terminada])
    mockedAddIncident.mockResolvedValueOnce(undefined).mockRejectedValueOnce(errorApi(400, { what: 'Escribe qué pasó.' }))
    mockedDeleteIncident.mockRejectedValueOnce(errorApi(404, { detail: 'No encontrado.' })).mockResolvedValueOnce(undefined)
    renderWithProviders(<AdminPilotPage />)
    await abrirSesion()
    const anotados = screen.getByRole('list', { name: 'Incidentes anotados' })
    expect(within(anotados).getByText('T4 · Búsqueda y música · severidad 2: no encontró la búsqueda')).toBeInTheDocument()

    // Solo las tareas de su perfil, o ninguna
    const tareas = within(screen.getByLabelText('Tarea')).getAllByRole('option').map((o) => o.textContent)
    expect(tareas).toEqual(['T1', 'T4', 'T7', 'Ninguna'])
    expect(screen.getByRole('button', { name: 'Anotar' })).toBeDisabled()
    fireEvent.change(screen.getByLabelText('Tarea'), { target: { value: '' } })
    fireEvent.change(screen.getByLabelText('Módulo'), { target: { value: 'Otro' } })
    fireEvent.change(screen.getByLabelText('Severidad'), { target: { value: '3' } })
    fireEvent.change(screen.getByLabelText('Qué pasó'), { target: { value: ' se cayó el wifi ' } })
    fireEvent.click(screen.getByRole('button', { name: 'Anotar' }))
    await waitFor(() => expect(mockedAddIncident).toHaveBeenCalledWith('ses-1', { task: '', module: 'Otro', what: 'se cayó el wifi', severity: 3 }))
    await waitFor(() => expect(screen.getByLabelText('Qué pasó')).toHaveValue(''))

    fireEvent.change(screen.getByLabelText('Qué pasó'), { target: { value: 'otro' } })
    fireEvent.click(screen.getByRole('button', { name: 'Anotar' }))
    await waitFor(() => expect(toast.error).toHaveBeenCalledWith('Escribe qué pasó.'))
    expect(screen.getByLabelText('Qué pasó')).toHaveValue('otro')

    fireEvent.click(within(anotados).getByRole('button', { name: 'Quitar' }))
    await waitFor(() => expect(toast.error).toHaveBeenCalledWith('No encontrado.'))
    fireEvent.click(within(anotados).getByRole('button', { name: 'Quitar' }))
    await waitFor(() => expect(mockedDeleteIncident).toHaveBeenLastCalledWith('ses-1', 'inc-1'))
  })

  it('un incidente sin tarea ni módulo lo dice', async () => {
    mockedList.mockResolvedValue([makeSesionGuiada({ incidents: [{ id: 'i', task: '', module: '', what: 'wifi', severity: 1 }] })])
    renderWithProviders(<AdminPilotPage />)
    await abrirSesion()
    expect(screen.getByText('Sin tarea · Sin módulo · severidad 1: wifi')).toBeInTheDocument()
  })

  it('muestra el consentimiento y el puntaje SUS, sin la firma ni los datos ya borrados', async () => {
    const sesiones = [
      makeSesionGuiada({ id: 'a', code: 'P01', consented: false }),
      makeSesionGuiada({ id: 'b', code: 'P02', response: makeRespuestaGuiada({ answered_at: null, has_signature: false }) }),
      makeSesionGuiada({ id: 'c', code: 'P03', response: makeRespuestaGuiada({ personal_data_erased: true, full_name: '', document: '' }) }),
      makeSesionGuiada({ id: 'd', code: 'P04', response: makeRespuestaGuiada({ sus_score: null, sus_interpretation: '' }) }),
      terminada,
    ].map((s) => ({ ...s, id: s.id === 'ses-1' ? 'e' : s.id, code: s.id === 'ses-1' ? 'P05' : s.code }))
    mockedList.mockResolvedValue(sesiones)
    renderWithProviders(<AdminPilotPage />)

    await abrirSesion('P01')
    expect(screen.getByText('Todavía no firma el consentimiento.')).toBeInTheDocument()
    expect(screen.getByText('El cuestionario se responde al terminar las tareas.')).toBeInTheDocument()
    await abrirSesion('P02')
    expect(screen.getByText('Firmó el consentimiento: Ana Pérez, documento 1085123456.')).toBeInTheDocument()
    await abrirSesion('P03')
    expect(screen.getByText('Firmó el consentimiento. Su nombre, documento y firma ya se borraron.')).toBeInTheDocument()
    await abrirSesion('P04')
    expect(screen.getByText('Respondió el cuestionario. Puntaje SUS: –.')).toBeInTheDocument()
    await abrirSesion('P05')
    expect(screen.getByText('Firmó el consentimiento: Ana Pérez, documento 1085123456, con su firma.')).toBeInTheDocument()
    expect(screen.getByText('Respondió el cuestionario. Puntaje SUS: 85 (Aceptable).')).toBeInTheDocument()
  })

  it('descarga el PDF del participante, y si falla lo dice', async () => {
    mockedList.mockResolvedValue([terminada])
    let terminar!: () => void
    mockedPdf.mockReturnValueOnce(new Promise<void>((r) => (terminar = r))).mockRejectedValueOnce(errorApi(500, { detail: 'Error del servidor.' }))
    renderWithProviders(<AdminPilotPage />)
    await abrirSesion()
    fireEvent.click(screen.getByRole('button', { name: 'Descargar el PDF' }))
    expect(await screen.findByRole('button', { name: 'Preparando…' })).toBeDisabled()
    expect(mockedPdf).toHaveBeenCalledWith(expect.objectContaining({ id: 'ses-1', code: 'P01' }))
    await act(async () => terminar())
    fireEvent.click(await screen.findByRole('button', { name: 'Descargar el PDF' }))
    await waitFor(() => expect(toast.error).toHaveBeenCalledWith('Error del servidor.'))
  })

  it('descarga los resultados (.xlsx) de todas las sesiones', async () => {
    mockedList.mockResolvedValue([])
    let terminar!: () => void
    mockedResults.mockReturnValueOnce(new Promise<void>((r) => (terminar = r))).mockRejectedValueOnce(errorApi(403, { detail: 'Sin permiso.' }))
    renderWithProviders(<AdminPilotPage />)
    fireEvent.click(screen.getByRole('button', { name: 'Descargar resultados (.xlsx)' }))
    expect(await screen.findByRole('button', { name: 'Preparando…' })).toBeDisabled()
    await act(async () => terminar())
    fireEvent.click(await screen.findByRole('button', { name: 'Descargar resultados (.xlsx)' }))
    await waitFor(() => expect(toast.error).toHaveBeenCalledWith('Sin permiso.'))
  })

  it('«Borrar datos personales del piloto» pide confirmar y dice cuántos borró', async () => {
    mockedList.mockResolvedValue([])
    mockedErase.mockResolvedValueOnce(3).mockResolvedValueOnce(0).mockRejectedValueOnce(errorApi(403, { detail: 'Sin permiso.' }))
    renderWithProviders(<AdminPilotPage />)
    const abrir = () => fireEvent.click(screen.getByRole('button', { name: 'Borrar datos personales del piloto' }))

    abrir()
    expect(screen.getByRole('alertdialog')).toHaveTextContent('Se borran el nombre, el documento y la firma de todos los participantes.')
    fireEvent.click(screen.getByRole('button', { name: 'Cancelar' }))
    expect(screen.queryByRole('alertdialog')).not.toBeInTheDocument()
    expect(mockedErase).not.toHaveBeenCalled()

    abrir()
    fireEvent.click(screen.getByRole('button', { name: 'Borrar' }))
    await waitFor(() => expect(toast.success).toHaveBeenCalledWith('Borramos los datos personales de 3 participante(s).'))
    expect(screen.queryByRole('alertdialog')).not.toBeInTheDocument()

    abrir()
    fireEvent.click(screen.getByRole('button', { name: 'Borrar' }))
    await waitFor(() => expect(toast.success).toHaveBeenCalledWith('No había datos personales por borrar.'))

    abrir()
    fireEvent.click(screen.getByRole('button', { name: 'Borrar' }))
    await waitFor(() => expect(toast.error).toHaveBeenCalledWith('Sin permiso.'))
  })

  it('borrar la sesión pide confirmar, y si falla lo dice', async () => {
    mockedList.mockResolvedValue([terminada])
    const confirmar = vi.spyOn(window, 'confirm').mockReturnValueOnce(false).mockReturnValue(true)
    mockedDelete.mockRejectedValueOnce(errorApi(404, { detail: 'No encontrado.' })).mockResolvedValueOnce(undefined)
    renderWithProviders(<AdminPilotPage />)
    await abrirSesion()

    fireEvent.click(screen.getByRole('button', { name: 'Borrar la sesión' }))
    expect(confirmar).toHaveBeenCalledWith('¿Borrar la sesión P01? Se pierden sus tiempos, notas, incidentes y respuestas.')
    expect(mockedDelete).not.toHaveBeenCalled()

    fireEvent.click(screen.getByRole('button', { name: 'Borrar la sesión' }))
    await waitFor(() => expect(toast.error).toHaveBeenCalledWith('No encontrado.'))

    mockedList.mockResolvedValue([])
    fireEvent.click(screen.getByRole('button', { name: 'Borrar la sesión' }))
    await waitFor(() => expect(toast.success).toHaveBeenCalledWith('Borramos la sesión P01.'))
    expect(mockedDelete).toHaveBeenLastCalledWith('ses-1')
    expect(await screen.findByText('Aún no hay sesiones.')).toBeInTheDocument()
    expect(screen.queryByLabelText('Código de ingreso')).not.toBeInTheDocument()
  })
})
