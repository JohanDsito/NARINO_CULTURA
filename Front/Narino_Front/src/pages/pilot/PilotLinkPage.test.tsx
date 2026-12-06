import { StrictMode } from 'react'
import { beforeEach, describe, expect, it, vi } from 'vitest'
import { screen, waitFor } from '@testing-library/react'
import { AxiosError, AxiosHeaders } from 'axios'

import { getPilotParticipant, redeemPilotLink } from '@/api/pilot.api'
import { SIN_CONEXION_PILOTO, clavePiloto } from '@/hooks/usePilot'
import PilotLinkPage from '@/pages/pilot/PilotLinkPage'
import { usePilotStore } from '@/store/pilotStore'
import { makeSesionGuiada } from '@/test/fixtures'
import { renderWithProviders } from '@/test/render'

vi.mock('@/api/pilot.api', () => ({ redeemPilotLink: vi.fn(), getPilotParticipant: vi.fn() }))
const mockedCanjear = vi.mocked(redeemPilotLink)
const mockedVer = vi.mocked(getPilotParticipant)

function errorApi(status: number, detail: string) {
  const config = { headers: new AxiosHeaders() }
  return new AxiosError('x', 'ERR', config, null, { status, statusText: '', headers: {}, config, data: { detail } })
}

const abrir = () =>
  renderWithProviders(
    <StrictMode>
      <PilotLinkPage />
    </StrictMode>,
    { route: '/piloto/tok-123', path: '/piloto/:token' },
  )

describe('PilotLinkPage (`/piloto/<token>`: el QR de la prueba)', () => {
  beforeEach(() => {
    vi.clearAllMocks()
    usePilotStore.setState({ codigo: null, busquedas: 0 })
  })

  it('usa el enlace una sola vez, entra al modo piloto y lleva al consentimiento', async () => {
    const sesion = makeSesionGuiada({ consented: false })
    mockedCanjear.mockResolvedValue({ ...sesion, join_code: 'ABC234' })
    const { queryClient } = abrir()
    expect(screen.getByText('Entrando a la prueba…')).toBeInTheDocument()
    await waitFor(() => expect(screen.getByTestId('location')).toHaveTextContent('/piloto/consentimiento'))
    // Aunque React monte dos veces en desarrollo, el enlace se pide una sola vez
    expect(mockedCanjear).toHaveBeenCalledTimes(1)
    expect(mockedCanjear.mock.calls[0][0]).toBe('tok-123')
    expect(usePilotStore.getState().codigo).toBe('ABC234')
    expect(queryClient.getQueryData(clavePiloto('ABC234'))).not.toHaveProperty('join_code')
  })

  it('con el consentimiento ya firmado va al inicio', async () => {
    mockedCanjear.mockResolvedValue({ ...makeSesionGuiada(), join_code: 'ABC234' })
    abrir()
    await waitFor(() => expect(screen.getByTestId('location')).toHaveTextContent(/^\/$/))
  })

  it('si ya se usó o venció, lo dice y ofrece el código de respaldo', async () => {
    mockedCanjear.mockRejectedValue(errorApi(404, 'Este enlace de la prueba ya se usó o venció.'))
    abrir()
    expect(await screen.findByRole('alert')).toHaveTextContent('Este enlace de la prueba ya se usó o venció.')
    expect(screen.getByRole('button', { name: 'Vengo a la prueba piloto' })).toBeInTheDocument()
    expect(mockedVer).not.toHaveBeenCalled()
  })

  it('6-dic: si se vuelve a abrir con la prueba ya en curso en este navegador, sigue en ella sin el error', async () => {
    usePilotStore.setState({ codigo: 'ABC234' })
    mockedCanjear.mockRejectedValue(errorApi(404, 'Este enlace de la prueba ya se usó o venció.'))
    abrir()
    await waitFor(() => expect(screen.getByTestId('location')).toHaveTextContent('/piloto/consentimiento'))
    expect(screen.queryByRole('alert')).not.toBeInTheDocument()
    expect(usePilotStore.getState().codigo).toBe('ABC234')
  })

  it('sin conexión lo dice', async () => {
    mockedCanjear.mockRejectedValue(new Error('Network Error'))
    abrir()
    expect(await screen.findByRole('alert')).toHaveTextContent(SIN_CONEXION_PILOTO)
  })
})
