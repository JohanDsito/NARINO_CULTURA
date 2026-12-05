import { beforeEach, describe, expect, it, vi } from 'vitest'
import { fireEvent, screen, waitFor } from '@testing-library/react'
import { toast } from 'sonner'

import { getDivipola, getMyShippingSettings, saveMyShippingSettings } from '@/api/shipping.api'
import { ShippingSettingsForm } from '@/components/artist/shipping-settings-form'
import { renderWithProviders } from '@/test/render'
import type { ShippingSettings } from '@/types'

vi.mock('@/api/shipping.api', () => ({
  getMyShippingSettings: vi.fn(),
  saveMyShippingSettings: vi.fn(),
  getDivipola: vi.fn(),
}))
vi.mock('sonner', () => ({ toast: { success: vi.fn(), error: vi.fn() } }))

const mockedGet = vi.mocked(getMyShippingSettings)
const mockedSave = vi.mocked(saveMyShippingSettings)

const guardados: ShippingSettings = {
  origin_municipality: '52001',
  ships: true,
  rate_local: '0.00',
  rate_department: '12000.00',
  rate_national: null,
  pickup: true,
  pickup_address: 'Taller, Calle 18 # 25-30',
  pickup_schedule: 'Sábados',
  return_address: '',
  dispatch_days: 3,
}

const guardar = () => fireEvent.click(screen.getByRole('button', { name: 'Guardar envíos' }))

describe('ShippingSettingsForm («Envíos»)', () => {
  beforeEach(() => {
    vi.clearAllMocks()
    vi.mocked(getDivipola).mockResolvedValue({
      source: 'DANE',
      updated: '2025-01-24',
      departments: [{ code: '52', name: 'Nariño', municipalities: [{ code: '52001', name: 'Pasto' }] }],
    })
  })

  it('sin configurar, avisa que lo necesita para vender y valida como el backend', async () => {
    mockedGet.mockResolvedValue(null)
    renderWithProviders(<ShippingSettingsForm />)
    expect(await screen.findByText('Configura tus envíos para poder vender tus obras.')).toBeInTheDocument()

    guardar()
    expect(await screen.findByText('Elige un municipio de la lista.')).toBeInTheDocument()
    expect(screen.getByText('Pon la tarifa de al menos una zona, o marca «gratis» (0).')).toBeInTheDocument()

    fireEvent.change(screen.getByLabelText('A tu municipio'), { target: { value: '12.000' } })
    fireEvent.change(screen.getByLabelText(/Plazo de despacho/), { target: { value: '11' } })
    guardar()
    expect(await screen.findByText('Escribe la tarifa en pesos, sin puntos ni comas.')).toBeInTheDocument()
    expect(screen.getByText('El plazo de despacho va de 1 a 10 días hábiles.')).toBeInTheDocument()

    fireEvent.click(screen.getByRole('checkbox', { name: 'Envío por transportadora' }))
    expect(screen.queryByLabelText('A tu municipio')).not.toBeInTheDocument()
    guardar()
    expect(
      await screen.findByText('Elige al menos una forma de entrega: envío por transportadora o recoger en persona.'),
    ).toBeInTheDocument()

    fireEvent.click(screen.getByRole('checkbox', { name: 'Recoger en persona' }))
    guardar()
    expect(await screen.findByText('Escribe la dirección o el punto donde entregas.')).toBeInTheDocument()
    expect(mockedSave).not.toHaveBeenCalled()
  })

  it('carga lo guardado (tarifas en pesos enteros; vacía si no envía) y lo guarda igual que el backend', async () => {
    mockedGet.mockResolvedValue(guardados)
    mockedSave.mockResolvedValue(guardados)
    renderWithProviders(<ShippingSettingsForm />)
    await waitFor(() => expect(screen.getByLabelText('Al resto de tu departamento')).toHaveValue('12000'))
    expect(screen.queryByText('Configura tus envíos para poder vender tus obras.')).not.toBeInTheDocument()
    expect(screen.getByLabelText('A tu municipio')).toHaveValue('0')
    expect(screen.getByLabelText('Al resto de Colombia')).toHaveValue('')
    expect(screen.getByLabelText('Al resto de Colombia')).toHaveAttribute('placeholder', 'No envío a esta zona')
    await waitFor(() => expect(screen.getByLabelText('Municipio desde donde envías')).toHaveValue('52001'))
    expect(screen.getByLabelText('Dónde entregas')).toHaveValue('Taller, Calle 18 # 25-30')

    fireEvent.change(screen.getByLabelText('Al resto de Colombia'), { target: { value: ' 25000 ' } })
    // V-0037 (F): a dónde le devuelven una obra por retracto
    expect(screen.getByLabelText('Dirección de devolución (opcional)')).toHaveValue('')
    fireEvent.change(screen.getByLabelText('Dirección de devolución (opcional)'), { target: { value: ' Calle 20 # 30-10 ' } })
    guardar()
    await waitFor(() =>
      expect(mockedSave).toHaveBeenCalledWith({
        origin_municipality: '52001',
        ships: true,
        rate_local: '0',
        rate_department: '12000',
        rate_national: '25000',
        pickup: true,
        pickup_address: 'Taller, Calle 18 # 25-30',
        pickup_schedule: 'Sábados',
        return_address: 'Calle 20 # 30-10',
        dispatch_days: 3,
      }),
    )
    expect(toast.success).toHaveBeenCalledWith('Guardamos tus envíos.')
  })

  it('si el servidor rechaza, lo avisa; mientras guarda, el botón lo dice', async () => {
    mockedGet.mockResolvedValue(guardados)
    mockedSave.mockRejectedValueOnce(new Error('Elige un municipio de la lista.')).mockReturnValueOnce(new Promise(() => {}))
    renderWithProviders(<ShippingSettingsForm />)
    await waitFor(() => expect(screen.getByLabelText('Municipio desde donde envías')).toHaveValue('52001'))
    fireEvent.change(screen.getByLabelText('Al resto de Colombia'), { target: { value: '' } })
    guardar()
    await waitFor(() => expect(toast.error).toHaveBeenCalledWith('Elige un municipio de la lista.'))
    expect(mockedSave.mock.calls[0][0].rate_national).toBeNull()
    guardar()
    expect(await screen.findByRole('button', { name: 'Guardando…' })).toBeDisabled()
  })
})
