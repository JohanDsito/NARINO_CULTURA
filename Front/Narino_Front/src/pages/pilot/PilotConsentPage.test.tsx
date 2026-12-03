import { afterEach, beforeEach, describe, expect, it, vi } from 'vitest'
import { act, fireEvent, screen, waitFor } from '@testing-library/react'
import { AxiosError, AxiosHeaders } from 'axios'

import { getPilotParticipant, getPilotQuestionnaire, sendPilotConsent } from '@/api/pilot.api'
import { SIN_CONEXION_PILOTO, clavePiloto } from '@/hooks/usePilot'
import type { SesionParticipante } from '@/pilot/guia'
import PilotConsentPage from '@/pages/pilot/PilotConsentPage'
import { usePilotStore } from '@/store/pilotStore'
import { CUESTIONARIO, makeSesionGuiada } from '@/test/fixtures'
import { renderWithProviders } from '@/test/render'

vi.mock('@/api/pilot.api', () => ({ getPilotParticipant: vi.fn(), getPilotQuestionnaire: vi.fn(), sendPilotConsent: vi.fn() }))
const mockedVer = vi.mocked(getPilotParticipant)
const mockedTextos = vi.mocked(getPilotQuestionnaire)
const mockedFirmar = vi.mocked(sendPilotConsent)

function errorApi(status: number, data: unknown) {
  const config = { headers: new AxiosHeaders() }
  return new AxiosError('x', 'ERR', config, null, { status, statusText: '', headers: {}, config, data })
}

const sinFirmar = (): SesionParticipante => makeSesionGuiada({ consented: false })
const PNG = 'data:image/png;base64,iVBORw0KGgo='

/** Un lienzo 2D de mentira: jsdom no dibuja. */
function lienzoFalso() {
  const ctx = { beginPath: vi.fn(), moveTo: vi.fn(), lineTo: vi.fn(), stroke: vi.fn(), clearRect: vi.fn() }
  const getContext = vi.spyOn(HTMLCanvasElement.prototype, 'getContext').mockReturnValue(ctx as unknown as CanvasRenderingContext2D)
  vi.spyOn(HTMLCanvasElement.prototype, 'toDataURL').mockReturnValue(PNG)
  return { ctx, getContext }
}

const lienzo = () => screen.getByRole('img', { name: 'Espacio para firmar con el dedo o el mouse' })

describe('PilotConsentPage (consentimiento con firma, antes de la T1)', () => {
  beforeEach(() => {
    vi.clearAllMocks()
    usePilotStore.setState({ codigo: 'ABC234', busquedas: 0 })
    mockedTextos.mockResolvedValue(CUESTIONARIO)
  })
  afterEach(() => vi.restoreAllMocks())

  it('fuera del modo piloto explica cómo entrar', () => {
    usePilotStore.setState({ codigo: null })
    renderWithProviders(<PilotConsentPage />)
    expect(screen.getByText(/Entra con el QR o con el código/)).toBeInTheDocument()
    fireEvent.click(screen.getByRole('link', { name: 'Ir al inicio de sesión' }))
    expect(screen.getByTestId('location')).toHaveTextContent('/login')
  })

  it('mientras carga la prueba lo dice, y si ya firmó no vuelve a pedirlo', async () => {
    let responder!: (s: SesionParticipante) => void
    mockedVer.mockReturnValue(new Promise((r) => (responder = r)))
    renderWithProviders(<PilotConsentPage />)
    expect(screen.getByText('Cargando…')).toBeInTheDocument()
    await act(async () => responder(makeSesionGuiada()))
    expect(await screen.findByText(/Ya firmó el consentimiento/)).toBeInTheDocument()
    fireEvent.click(screen.getByRole('link', { name: 'Ir al inicio' }))
    expect(screen.getByTestId('location')).toHaveTextContent(/^\/$/)
  })

  it('sin los textos lo dice; mientras llegan, espera', async () => {
    mockedVer.mockResolvedValue(sinFirmar())
    mockedTextos.mockReturnValueOnce(new Promise(() => {}))
    const { unmount } = renderWithProviders(<PilotConsentPage />)
    await waitFor(() => expect(mockedTextos).toHaveBeenCalled())
    expect(screen.getByText('Cargando…')).toBeInTheDocument()
    unmount()

    mockedTextos.mockRejectedValueOnce(new Error('Network Error'))
    renderWithProviders(<PilotConsentPage />)
    expect(await screen.findByRole('alert')).toHaveTextContent(SIN_CONEXION_PILOTO)
  })

  it('firma con todo lo del formato y sigue a la T1', async () => {
    lienzoFalso()
    mockedVer.mockResolvedValue(sinFirmar())
    let responder!: (s: SesionParticipante) => void
    mockedFirmar.mockReturnValue(new Promise((r) => (responder = r)))
    const { queryClient } = renderWithProviders(<PilotConsentPage />, { route: '/piloto/consentimiento' })

    expect(await screen.findByText('Declaro que estudiantes de Ingeniería de Software…')).toBeInTheDocument()
    expect(screen.getByRole('heading', { name: 'Consentimiento informado' })).toBeInTheDocument()
    fireEvent.click(screen.getByLabelText('Leí el consentimiento y autorizo el tratamiento de mis datos personales'))
    fireEvent.change(screen.getByLabelText('Nombre completo'), { target: { value: ' Ana Pérez ' } })
    fireEvent.change(screen.getByLabelText('Número de documento'), { target: { value: ' 1085123456 ' } })
    fireEvent.click(screen.getByRole('radio', { name: 'No' }))
    fireEvent.click(screen.getByRole('radio', { name: 'Sí' }))
    fireEvent.click(screen.getByRole('radio', { name: 'No autorizo fotos' }))
    fireEvent.pointerDown(lienzo(), { clientX: 10, clientY: 10 })
    fireEvent.pointerMove(lienzo(), { clientX: 40, clientY: 30 })
    fireEvent.pointerUp(lienzo())

    fireEvent.click(screen.getByRole('button', { name: 'Firmar y empezar' }))
    expect(await screen.findByRole('button', { name: 'Guardando…' })).toBeDisabled()
    expect(mockedFirmar).toHaveBeenCalledWith('ABC234', {
      autorizo: true,
      nombre: 'Ana Pérez',
      documento: '1085123456',
      nombreEnDocumento: true,
      fotos: 'No autorizo fotos',
      firma: PNG,
    })
    const firmada = makeSesionGuiada()
    await act(async () => responder(firmada))
    await waitFor(() => expect(screen.getByTestId('location')).toHaveTextContent(/^\/$/))
    expect(queryClient.getQueryData(clavePiloto('ABC234'))).toEqual(firmada)
  })

  it('cada error va en su campo; uno que no es de un campo va abajo', async () => {
    lienzoFalso()
    mockedVer.mockResolvedValue(sinFirmar())
    mockedFirmar
      .mockRejectedValueOnce(
        errorApi(400, {
          autorizo: 'Para participar, marque que leyó el consentimiento.',
          nombre: 'Escriba su nombre completo.',
          documento: 'Escriba el número de documento.',
          nombreEnDocumento: 'Elija una opción.',
          fotos: 'Elija una de las opciones de fotos.',
          firma: 'Firme en el recuadro.',
        }),
      )
      .mockRejectedValueOnce(errorApi(409, { detail: 'El consentimiento ya está firmado.' }))
      .mockRejectedValueOnce(new Error('Network Error'))
    renderWithProviders(<PilotConsentPage />)
    fireEvent.click(await screen.findByRole('button', { name: 'Firmar y empezar' }))
    for (const mensaje of [
      'Para participar, marque que leyó el consentimiento.',
      'Escriba su nombre completo.',
      'Escriba el número de documento.',
      'Elija una opción.',
      'Elija una de las opciones de fotos.',
      'Firme en el recuadro.',
    ]) {
      expect(await screen.findByText(mensaje)).toBeInTheDocument()
    }
    expect(screen.queryByRole('alert')).not.toBeInTheDocument()

    fireEvent.click(screen.getByRole('button', { name: 'Firmar y empezar' }))
    expect(await screen.findByRole('alert')).toHaveTextContent('El consentimiento ya está firmado.')
    fireEvent.click(screen.getByRole('button', { name: 'Firmar y empezar' }))
    await waitFor(() => expect(screen.getByRole('alert')).toHaveTextContent(SIN_CONEXION_PILOTO))
  })

  it('la firma: un toque sin trazo no cuenta, «Borrar la firma» la quita y el trazo sigue el tamaño en pantalla', async () => {
    const { ctx } = lienzoFalso()
    mockedVer.mockResolvedValue(sinFirmar())
    mockedFirmar.mockRejectedValue(new Error('x'))
    renderWithProviders(<PilotConsentPage />)
    await screen.findByRole('button', { name: 'Firmar y empezar' })
    vi.spyOn(lienzo(), 'getBoundingClientRect').mockReturnValue({ left: 0, top: 0, width: 300, height: 100 } as DOMRect)

    // Mover o soltar sin haber empezado no dibuja
    fireEvent.pointerMove(lienzo(), { clientX: 5, clientY: 5 })
    fireEvent.pointerLeave(lienzo())
    expect(ctx.lineTo).not.toHaveBeenCalled()
    // Un toque sin mover no es una firma
    fireEvent.pointerDown(lienzo(), { clientX: 10, clientY: 10 })
    fireEvent.pointerUp(lienzo())
    fireEvent.click(screen.getByRole('button', { name: 'Firmar y empezar' }))
    await waitFor(() => expect(mockedFirmar).toHaveBeenCalledTimes(1))
    expect(mockedFirmar.mock.calls[0][1].firma).toBeNull()

    // En pantalla mide la mitad: el punto (10, 10) es (20, 20) en el lienzo
    fireEvent.pointerDown(lienzo(), { clientX: 10, clientY: 10 })
    expect(ctx.moveTo).toHaveBeenLastCalledWith(20, 20)
    fireEvent.pointerMove(lienzo(), { clientX: 50, clientY: 50 })
    fireEvent.pointerLeave(lienzo())
    fireEvent.click(screen.getByRole('button', { name: 'Borrar la firma' }))
    expect(ctx.clearRect).toHaveBeenCalledWith(0, 0, 600, 200)
    fireEvent.click(screen.getByRole('button', { name: 'Firmar y empezar' }))
    await waitFor(() => expect(mockedFirmar).toHaveBeenCalledTimes(2))
    expect(mockedFirmar.mock.calls[1][1].firma).toBeNull()
  })

  it('un navegador sin lienzo 2D no se rompe', async () => {
    const { getContext } = lienzoFalso()
    getContext.mockReturnValue(null)
    mockedVer.mockResolvedValue(sinFirmar())
    renderWithProviders(<PilotConsentPage />)
    await screen.findByRole('button', { name: 'Firmar y empezar' })
    fireEvent.pointerDown(lienzo(), { clientX: 10, clientY: 10 })
    fireEvent.pointerUp(lienzo())
    fireEvent.click(screen.getByRole('button', { name: 'Borrar la firma' }))

    // Y si el lienzo deja de responder a mitad del trazo, tampoco
    const ctx = { beginPath: vi.fn(), moveTo: vi.fn(), lineTo: vi.fn(), stroke: vi.fn(), clearRect: vi.fn() }
    getContext.mockReturnValueOnce(ctx as unknown as CanvasRenderingContext2D).mockReturnValue(null)
    fireEvent.pointerDown(lienzo(), { clientX: 10, clientY: 10 })
    fireEvent.pointerMove(lienzo(), { clientX: 20, clientY: 20 })
    expect(ctx.lineTo).not.toHaveBeenCalled()
  })
})
