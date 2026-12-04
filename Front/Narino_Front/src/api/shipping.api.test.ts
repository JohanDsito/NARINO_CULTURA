import { beforeEach, describe, expect, it, vi } from 'vitest'

import axiosInstance from './axiosInstance'
import {
  changedTotal,
  confirmReceived,
  confirmWithCode,
  createAddress,
  deleteAddress,
  getAddresses,
  getDivipola,
  getMyShippingSettings,
  getSellersMissingData,
  markReady,
  markShipped,
  missingSaleData,
  quoteCart,
  quoteOrder,
  saveMyShippingSettings,
  setOrderDelivery,
  updateAddress,
} from './shipping.api'
import type { AddressInput, ShippingSettings } from '@/types'

vi.mock('@/api/axiosInstance', () => ({
  default: { get: vi.fn(), post: vi.fn(), put: vi.fn(), patch: vi.fn(), delete: vi.fn() },
}))

const mocked = vi.mocked(axiosInstance)
const axiosError = (status: number, data: unknown) => ({ isAxiosError: true, response: { status, data } })

const envios: ShippingSettings = {
  origin_municipality: '52001',
  ships: true,
  rate_local: '0.00',
  rate_department: '12000.00',
  rate_national: null,
  pickup: false,
  pickup_address: '',
  pickup_schedule: '',
  return_address: '',
  dispatch_days: 5,
}

describe('shipping.api', () => {
  beforeEach(() => vi.clearAllMocks())

  it('la DIVIPOLA y los «Envíos» del artista; sin configurar (404) es null', async () => {
    mocked.get.mockResolvedValueOnce({ data: { departments: [] } })
    expect(await getDivipola()).toEqual({ departments: [] })
    expect(mocked.get).toHaveBeenLastCalledWith('/api/v1/shipping/divipola/')
    mocked.get.mockResolvedValueOnce({ data: envios })
    expect(await getMyShippingSettings()).toEqual(envios)
    expect(mocked.get).toHaveBeenLastCalledWith('/api/v1/artists/me/shipping/')
    mocked.get.mockRejectedValueOnce(axiosError(404, {}))
    expect(await getMyShippingSettings()).toBeNull()
    const caida = axiosError(500, {})
    mocked.get.mockRejectedValueOnce(caida)
    await expect(getMyShippingSettings()).rejects.toBe(caida)
    mocked.put.mockResolvedValueOnce({ data: envios })
    expect(await saveMyShippingSettings(envios)).toEqual(envios)
    expect(mocked.put).toHaveBeenCalledWith('/api/v1/artists/me/shipping/', envios)
  })

  it('«Mis direcciones»: listar, crear, editar y borrar', async () => {
    const direccion = { recipient_name: 'Carmen' } as AddressInput
    mocked.get.mockResolvedValueOnce({ data: [] })
    expect(await getAddresses()).toEqual([])
    expect(mocked.get).toHaveBeenLastCalledWith('/api/v1/shipping/addresses/')
    mocked.post.mockResolvedValueOnce({ data: { id: 'a1' } })
    expect(await createAddress(direccion)).toEqual({ id: 'a1' })
    expect(mocked.post).toHaveBeenLastCalledWith('/api/v1/shipping/addresses/', direccion)
    mocked.patch.mockResolvedValueOnce({ data: { id: 'a1', is_default: true } })
    expect(await updateAddress('a1', { is_default: true })).toEqual({ id: 'a1', is_default: true })
    expect(mocked.patch).toHaveBeenLastCalledWith('/api/v1/shipping/addresses/a1/', { is_default: true })
    mocked.delete.mockResolvedValueOnce({})
    await deleteAddress('a1')
    expect(mocked.delete).toHaveBeenLastCalledWith('/api/v1/shipping/addresses/a1/')
  })

  it('cotiza el carrito y la orden, y fija la entrega de la orden', async () => {
    const entrega = { address_id: 'a1', deliveries: [{ artist_id: 'ar1', method: 'ENVIO' as const }] }
    mocked.post.mockResolvedValue({ data: { groups: [] } })
    await quoteCart(entrega)
    expect(mocked.post).toHaveBeenLastCalledWith('/api/v1/marketplace/quote/', entrega)
    await quoteOrder('o1', { address_id: null })
    expect(mocked.post).toHaveBeenLastCalledWith('/api/v1/marketplace/orders/o1/quote/', { address_id: null })
    mocked.put.mockResolvedValueOnce({ data: { id: 'o1' } })
    expect(await setOrderDelivery('o1', { ...entrega, expected_total: '115000.00' })).toEqual({ id: 'o1' })
    expect(mocked.put).toHaveBeenLastCalledWith('/api/v1/marketplace/orders/o1/delivery/', {
      ...entrega,
      expected_total: '115000.00',
    })
  })

  it('«Marcar como enviada» va en JSON sin foto y en multipart con ella', async () => {
    mocked.post.mockResolvedValue({ data: { id: 's1' } })
    await markShipped('s1', { carrier: 'ENVIA', tracking_number: '123' })
    expect(mocked.post).toHaveBeenLastCalledWith('/api/v1/shipping/shipments/s1/ship/', {
      carrier: 'ENVIA',
      tracking_number: '123',
    })
    const foto = new File(['x'], 'guia.png', { type: 'image/png' })
    await markShipped('s1', { carrier: '472', tracking_number: 'RN1', proof_image: foto })
    const [url, form, config] = mocked.post.mock.lastCall!
    expect(url).toBe('/api/v1/shipping/shipments/s1/ship/')
    expect(config).toEqual({ headers: { 'Content-Type': 'multipart/form-data' } })
    const datos = form as FormData
    expect([datos.get('carrier'), datos.get('tracking_number'), datos.get('tracking_url')]).toEqual(['472', 'RN1', ''])
    expect(datos.get('proof_image')).toBe(foto)
    await markShipped('s1', { carrier: 'ENVIA', tracking_number: '1', tracking_url: 'https://r.co/1', proof_image: foto })
    expect((mocked.post.mock.lastCall![1] as FormData).get('tracking_url')).toBe('https://r.co/1')
  })

  it('los demás pasos del envío y la lista del administrador', async () => {
    mocked.post.mockResolvedValue({ data: { id: 's1' } })
    await markReady('s1')
    expect(mocked.post).toHaveBeenLastCalledWith('/api/v1/shipping/shipments/s1/ready/')
    await confirmWithCode('s1', 'ABC234')
    expect(mocked.post).toHaveBeenLastCalledWith('/api/v1/shipping/shipments/s1/deliver/', { code: 'ABC234' })
    await confirmReceived('s1')
    expect(mocked.post).toHaveBeenLastCalledWith('/api/v1/shipping/shipments/s1/received/')
    mocked.get.mockResolvedValueOnce({ data: [] })
    expect(await getSellersMissingData()).toEqual([])
    expect(mocked.get).toHaveBeenLastCalledWith('/api/v1/admin/sellers/missing-data/')
  })

  it('lee el total nuevo de un 409 y lo que le falta al artista para vender', () => {
    expect(changedTotal(axiosError(409, { detail: 'El total cambió…', total: '115000.00' }))).toBe('115000.00')
    expect(changedTotal(axiosError(409, { detail: 'Ya iniciaste el pago…' }))).toBeNull()
    expect(changedTotal(axiosError(400, { total: '1' }))).toBeNull()
    expect(changedTotal(new Error('red'))).toBeNull()
    expect(missingSaleData(axiosError(400, { detail: '…', missing: ['shipping'] }))).toEqual(['shipping'])
    expect(missingSaleData(axiosError(400, { detail: '…' }))).toBeNull()
    expect(missingSaleData({ isAxiosError: true })).toBeNull()
    expect(missingSaleData(new Error('red'))).toBeNull()
  })
})
