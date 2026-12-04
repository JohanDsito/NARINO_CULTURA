import { beforeEach, describe, expect, it, vi } from 'vitest'

import axiosInstance from './axiosInstance'
import {
  acceptCancel,
  confirmReturnReceived,
  getAdminClaim,
  getAdminClaims,
  openClaim,
  registerRefund,
  requestRefundAccount,
  resolveClaim,
  respondClaim,
  sendRefundAccount,
  setReturnAddress,
} from './claims.api'
import type { RefundAccount } from '@/types'

vi.mock('@/api/axiosInstance', () => ({ default: { get: vi.fn(), post: vi.fn() } }))

const mocked = vi.mocked(axiosInstance)
const MULTIPART = { headers: { 'Content-Type': 'multipart/form-data' } }

describe('claims.api', () => {
  beforeEach(() => {
    vi.clearAllMocks()
    mocked.get.mockResolvedValue({ data: 'leido' })
    mocked.post.mockResolvedValue({ data: 'hecho' })
  })

  it('«Tengo un problema» va en multipart con cada foto', async () => {
    const fotos = [new File(['a'], 'a.png', { type: 'image/png' }), new File(['b'], 'b.png', { type: 'image/png' })]
    expect(await openClaim('s1', { reason: 'DANADA', description: 'Rota', photos: fotos })).toBe('hecho')
    const [url, form, config] = mocked.post.mock.lastCall!
    expect([url, config]).toEqual(['/api/v1/shipping/shipments/s1/claim/', MULTIPART])
    const datos = form as FormData
    expect([datos.get('reason'), datos.get('description'), datos.getAll('photos')]).toEqual(['DANADA', 'Rota', fotos])
  })

  it('la versión del artista va en multipart', async () => {
    const foto = new File(['a'], 'guia.png', { type: 'image/png' })
    expect(await respondClaim('c1', { response: 'La empaqué bien', photos: [foto] })).toBe('hecho')
    const [url, form, config] = mocked.post.mock.lastCall!
    expect([url, config]).toEqual(['/api/v1/shipping/claims/c1/artist-response/', MULTIPART])
    expect([(form as FormData).get('response'), (form as FormData).getAll('photos')]).toEqual(['La empaqué bien', [foto]])
  })

  it('los pasos del artista y del comprador', async () => {
    expect(await acceptCancel('c1')).toBe('hecho')
    expect(mocked.post).toHaveBeenLastCalledWith('/api/v1/shipping/claims/c1/accept-cancel/')
    expect(await setReturnAddress('c1', 'Calle 1')).toBe('hecho')
    expect(mocked.post).toHaveBeenLastCalledWith('/api/v1/shipping/claims/c1/return-address/', { address: 'Calle 1' })
    expect(await confirmReturnReceived('c1')).toBe('hecho')
    expect(mocked.post).toHaveBeenLastCalledWith('/api/v1/shipping/claims/c1/return-received/')
    const cuenta = { holder_name: 'Carmen' } as RefundAccount
    expect(await sendRefundAccount('c1', cuenta)).toBe('hecho')
    expect(mocked.post).toHaveBeenLastCalledWith('/api/v1/shipping/claims/c1/refund-account/', cuenta)
  })

  it('el panel de la administración', async () => {
    expect(await getAdminClaims('ABIERTO')).toBe('leido')
    expect(mocked.get).toHaveBeenLastCalledWith('/api/v1/admin/claims/', { params: { status: 'ABIERTO' } })
    await getAdminClaims()
    expect(mocked.get).toHaveBeenLastCalledWith('/api/v1/admin/claims/', { params: undefined })
    expect(await getAdminClaim('c1')).toBe('leido')
    expect(mocked.get).toHaveBeenLastCalledWith('/api/v1/admin/claims/c1/')
    expect(await resolveClaim('c1', { decision: 'ARTISTA', note: 'Bien' })).toBe('hecho')
    expect(mocked.post).toHaveBeenLastCalledWith('/api/v1/admin/claims/c1/resolve/', { decision: 'ARTISTA', note: 'Bien' })
    expect(await requestRefundAccount('c1')).toBe('hecho')
    expect(mocked.post).toHaveBeenLastCalledWith('/api/v1/admin/claims/c1/request-account/')
    expect(await registerRefund('c1', { refund_method: 'WOMPI', refund_reference: 'r-1' })).toBe('hecho')
    expect(mocked.post).toHaveBeenLastCalledWith('/api/v1/admin/claims/c1/refund/', { refund_method: 'WOMPI', refund_reference: 'r-1' })
  })
})
