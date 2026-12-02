import { describe, it, expect, beforeEach, vi } from 'vitest'

import axiosInstance from './axiosInstance'
import {
  getAdminPayouts,
  getMyPayoutAccount,
  getMyPayouts,
  markPayoutPaid,
  saveMyPayoutAccount,
  type PayoutAccount,
} from './payouts.api'

vi.mock('@/api/axiosInstance', () => ({
  default: { get: vi.fn(), post: vi.fn(), put: vi.fn() },
}))

const mockedAxios = vi.mocked(axiosInstance)
const cuenta: PayoutAccount = {
  holder_name: 'Ana',
  document_type: 'CC',
  document_number: '12345',
  method: 'NEQUI',
  bank_name: '',
  account_type: '',
  account_number: '',
  nequi_phone: '3001234567',
}

describe('payouts.api', () => {
  beforeEach(() => vi.clearAllMocks())

  it('Mis pagos y los datos de pago del artista', async () => {
    mockedAxios.get.mockResolvedValueOnce({ data: { results: [] } }).mockResolvedValueOnce({ data: cuenta })
    expect(await getMyPayouts()).toEqual({ results: [] })
    expect(mockedAxios.get).toHaveBeenLastCalledWith('/api/v1/payouts/me/')
    expect(await getMyPayoutAccount()).toEqual(cuenta)
    expect(mockedAxios.get).toHaveBeenLastCalledWith('/api/v1/artists/me/payout-account/')
  })

  it('sin datos de pago todavía (404) devuelve null; otros errores se propagan', async () => {
    mockedAxios.get.mockRejectedValueOnce({ isAxiosError: true, response: { status: 404 } })
    expect(await getMyPayoutAccount()).toBeNull()
    const caida = { isAxiosError: true, response: { status: 500 } }
    mockedAxios.get.mockRejectedValueOnce(caida)
    await expect(getMyPayoutAccount()).rejects.toBe(caida)
  })

  it('guarda los datos de pago con PUT', async () => {
    mockedAxios.put.mockResolvedValueOnce({ data: cuenta })
    expect(await saveMyPayoutAccount(cuenta)).toEqual(cuenta)
    expect(mockedAxios.put).toHaveBeenCalledWith('/api/v1/artists/me/payout-account/', cuenta)
  })

  it('Pagos a artistas: todas o filtradas por estado, y marcar una pagada', async () => {
    mockedAxios.get.mockResolvedValue({ data: { results: [] } })
    await getAdminPayouts()
    expect(mockedAxios.get).toHaveBeenLastCalledWith('/api/v1/admin/payouts/', { params: undefined })
    await getAdminPayouts('PENDIENTE')
    expect(mockedAxios.get).toHaveBeenLastCalledWith('/api/v1/admin/payouts/', { params: { status: 'PENDIENTE' } })
    mockedAxios.post.mockResolvedValueOnce({ data: { id: 'p1' } })
    expect(await markPayoutPaid('p1', { paid_at: '2026-12-01', transfer_reference: 'T-1' })).toEqual({ id: 'p1' })
    expect(mockedAxios.post).toHaveBeenCalledWith('/api/v1/admin/payouts/p1/mark-paid/', {
      paid_at: '2026-12-01',
      transfer_reference: 'T-1',
    })
  })
})
