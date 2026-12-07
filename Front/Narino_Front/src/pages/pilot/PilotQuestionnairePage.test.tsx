import { beforeEach, describe, expect, it, vi } from 'vitest'
import { act, fireEvent, screen, waitFor, within } from '@testing-library/react'
import { AxiosError, AxiosHeaders } from 'axios'

import { getPilotParticipant, getPilotQuestionnaire, sendPilotAnswers } from '@/api/pilot.api'
import { SIN_CONEXION_PILOTO } from '@/hooks/usePilot'
import type { SesionParticipante } from '@/pilot/guia'
import PilotQuestionnairePage from '@/pages/pilot/PilotQuestionnairePage'
import { usePilotStore } from '@/store/pilotStore'
import { CUESTIONARIO, makeSesionGuiada } from '@/test/fixtures'
import { renderWithProviders } from '@/test/render'

vi.mock('@/api/pilot.api', () => ({ getPilotParticipant: vi.fn(), getPilotQuestionnaire: vi.fn(), sendPilotAnswers: vi.fn() }))
const mockedVer = vi.mocked(getPilotParticipant)
const mockedTextos = vi.mocked(getPilotQuestionnaire)
const mockedEnviar = vi.mocked(sendPilotAnswers)

function errorApi(status: number, data: unknown) {
  const config = { headers: new AxiosHeaders() }
  return new AxiosError('x', 'ERR', config, null, { status, statusText: '', headers: {}, config, data })
}

/** Gestor que terminó sus tareas: en «Su forma de trabajar hoy» solo le tocan los eventos y el músico. */
const terminada = (cambios: Partial<SesionParticipante> = {}): SesionParticipante =>
  makeSesionGuiada({ current: null, finished_at: '2026-12-02T15:20:00Z', ...cambios })

// La pregunta es la leyenda de su fieldset. getByRole('group', { name }) calculaba el nombre accesible de toda la página
// en cada una de las 14 preguntas y, con la cobertura y la suite en paralelo, la prueba pasaba de los 20 s
const grupo = (pregunta: string) => screen.getByText(pregunta, { selector: 'legend' }).closest('fieldset')!

describe('PilotQuestionnairePage (el cuestionario del final, dentro de la plataforma)', () => {
  beforeEach(() => {
    vi.clearAllMocks()
    usePilotStore.setState({ codigo: 'ABC234', busquedas: 0 })
    mockedTextos.mockResolvedValue(CUESTIONARIO)
  })

  it('fuera del modo piloto explica cómo entrar', () => {
    usePilotStore.setState({ codigo: null })
    renderWithProviders(<PilotQuestionnairePage />)
    expect(screen.getByText(/Entra con el QR o con el código/)).toBeInTheDocument()
  })

  it('antes de terminar las tareas no se responde; mientras carga, espera', async () => {
    let responder!: (s: SesionParticipante) => void
    mockedVer.mockReturnValue(new Promise((r) => (responder = r)))
    renderWithProviders(<PilotQuestionnairePage />)
    expect(screen.getByText('Cargando…')).toBeInTheDocument()
    await act(async () => responder(makeSesionGuiada()))
    expect(await screen.findByText(/El cuestionario se responde al terminar las tareas/)).toBeInTheDocument()
  })

  it('ya respondido, agradece y deja salir del modo piloto', async () => {
    mockedVer.mockResolvedValue(terminada({ answered: true }))
    renderWithProviders(<PilotQuestionnairePage />)
    expect(await screen.findByText('Sus respuestas quedaron guardadas. ¡Gracias por participar!')).toBeInTheDocument()
    fireEvent.click(screen.getByRole('button', { name: 'Salir del modo piloto' }))
    expect(usePilotStore.getState().codigo).toBeNull()
  })

  it('sin los textos lo dice; mientras llegan, espera', async () => {
    mockedVer.mockResolvedValue(terminada())
    mockedTextos.mockReturnValueOnce(new Promise(() => {}))
    const { unmount } = renderWithProviders(<PilotQuestionnairePage />)
    await waitFor(() => expect(mockedTextos).toHaveBeenCalled())
    expect(screen.getByText('Cargando…')).toBeInTheDocument()
    unmount()
    mockedTextos.mockRejectedValueOnce(new Error('Network Error'))
    renderWithProviders(<PilotQuestionnairePage />)
    expect(await screen.findByRole('alert')).toHaveTextContent(SIN_CONEXION_PILOTO)
  })

  it('pregunta solo lo de su perfil y manda las respuestas; al guardarlas agradece', async () => {
    mockedVer.mockResolvedValue(terminada())
    let responder!: (s: SesionParticipante) => void
    mockedEnviar.mockReturnValue(new Promise((r) => (responder = r)))
    renderWithProviders(<PilotQuestionnairePage />)

    expect(await screen.findByRole('heading', { name: 'Sobre usted' })).toBeInTheDocument()
    // Gestor: no publica obras ni las vende
    expect(screen.queryByLabelText(CUESTIONARIO.questions.minObra)).not.toBeInTheDocument()
    expect(screen.queryByLabelText(CUESTIONARIO.questions.minVenta)).not.toBeInTheDocument()

    fireEvent.change(screen.getByLabelText('Municipio donde vive'), { target: { value: ' Pasto ' } })
    fireEvent.click(within(grupo('¿Cuánto usa aplicaciones en el celular?')).getByRole('radio', { name: 'Mucho' }))
    fireEvent.change(screen.getByLabelText(CUESTIONARIO.questions.minEvento), { target: { value: '45' } })
    CUESTIONARIO.sus_items.forEach((item, n) => {
      fireEvent.click(within(grupo(`${n + 1}. ${item}`)).getByRole('radio', { name: n % 2 ? '2' : '4' }))
    })
    fireEvent.click(within(grupo('¿La plataforma le sería útil para su actividad?')).getByRole('radio', { name: 'Sí' }))
    fireEvent.change(screen.getByLabelText('¿Por qué le sería útil o no?'), { target: { value: 'Ahorra tiempo.' } })
    fireEvent.click(within(grupo('¿La usaría?')).getByRole('radio', { name: 'Tal vez' }))
    fireEvent.change(screen.getByLabelText('Comentarios y sugerencias'), { target: { value: ' Bien. ' } })

    fireEvent.click(screen.getByRole('button', { name: 'Enviar mis respuestas' }))
    expect(await screen.findByRole('button', { name: 'Enviando…' })).toBeDisabled()
    expect(mockedEnviar).toHaveBeenCalledWith('ABC234', {
      municipio: 'Pasto',
      usoApps: 'Mucho',
      minEvento: '45',
      minMusico: '',
      sus: [4, 2, 4, 2, 4, 2, 4, 2, 4, 2],
      util: 'Sí',
      utilPorque: 'Ahorra tiempo.',
      usaria: 'Tal vez',
      usariaPorque: '',
      masUtil: '',
      masDificil: '',
      comentarios: 'Bien.',
    })
    await act(async () => responder(terminada({ answered: true })))
    expect(await screen.findByText('Sus respuestas quedaron guardadas. ¡Gracias por participar!')).toBeInTheDocument()
  })

  it('cada error va en su campo; uno que no es de un campo va abajo', async () => {
    mockedVer.mockResolvedValue(terminada())
    mockedEnviar
      .mockRejectedValueOnce(
        errorApi(400, {
          municipio: 'Responda esta pregunta.',
          usoApps: 'Elija cuánto usa aplicaciones.',
          minMusico: 'Escriba solo el número de minutos.',
          sus: 'Responda las 10 afirmaciones con un número del 1 al 5.',
          util: 'Elija si le sería útil.',
          usaria: 'Elija si la usaría.',
          comentarios: 'Use máximo 2000 caracteres.',
        }),
      )
      .mockRejectedValueOnce(errorApi(409, { detail: 'Sus respuestas ya están guardadas. ¡Gracias!' }))
    renderWithProviders(<PilotQuestionnairePage />)
    fireEvent.click(await screen.findByRole('button', { name: 'Enviar mis respuestas' }))
    for (const mensaje of [
      'Responda esta pregunta.',
      'Elija cuánto usa aplicaciones.',
      'Escriba solo el número de minutos.',
      'Responda las 10 afirmaciones con un número del 1 al 5.',
      'Elija si le sería útil.',
      'Elija si la usaría.',
      'Use máximo 2000 caracteres.',
    ]) {
      expect(await screen.findByText(mensaje)).toBeInTheDocument()
    }
    expect(screen.queryByRole('alert')).not.toBeInTheDocument()
    fireEvent.click(screen.getByRole('button', { name: 'Enviar mis respuestas' }))
    expect(await screen.findByRole('alert')).toHaveTextContent('Sus respuestas ya están guardadas. ¡Gracias!')
  })
})
