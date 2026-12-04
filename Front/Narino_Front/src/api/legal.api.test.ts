import { beforeEach, describe, expect, it, vi } from 'vitest'

const get = vi.hoisted(() => vi.fn())
const post = vi.hoisted(() => vi.fn())
vi.mock('./axiosInstance', () => ({ default: { get, post } }))

import { aceptarLegal, getLegalInfo } from './legal.api'

describe('legal.api (V-0037, G)', () => {
  beforeEach(() => vi.clearAllMocks())

  it('lee las versiones vigentes y la comisión', async () => {
    const info = { terms_version: '1.0', privacy_policy_version: '1.7', commission_percent: '10' }
    get.mockResolvedValueOnce({ data: info })
    await expect(getLegalInfo()).resolves.toEqual(info)
    expect(get).toHaveBeenCalledWith('/api/v1/legal/')
  })

  it('acepta las dos casillas y devuelve la cuenta con el rol del cliente', async () => {
    post.mockResolvedValueOnce({ data: { id: 'u1', email: 'a@test.com', role: 'COMPRADOR', legal_pending: false } })
    await expect(aceptarLegal()).resolves.toEqual(
      expect.objectContaining({ id: 'u1', role: 'buyer', legal_pending: false }),
    )
    expect(post).toHaveBeenCalledWith('/api/v1/users/me/legal/', { accept_privacy_policy: true, accept_terms: true })
  })
})
