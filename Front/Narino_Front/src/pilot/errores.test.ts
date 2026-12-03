import { beforeEach, describe, expect, it, vi } from 'vitest'
import { AxiosError, AxiosHeaders } from 'axios'

import axiosInstance from '@/api/axiosInstance'
import { escucharRechazos } from '@/pilot/errores'

vi.mock('@/api/axiosInstance', () => ({
  default: { interceptors: { response: { use: vi.fn(() => 7), eject: vi.fn() } } },
}))
const interceptores = vi.mocked(axiosInstance.interceptors.response)

function error(status: number | null, url?: string) {
  const config = { headers: new AxiosHeaders(), url }
  const respuesta = status === null ? undefined : { status, statusText: '', headers: {}, config, data: null }
  return new AxiosError('x', 'ERR', url === undefined ? undefined : config, null, respuesta)
}

describe('errores de la prueba piloto', () => {
  beforeEach(() => vi.clearAllMocks())

  it('cuenta los datos que la plataforma rechaza, no los de la prueba ni las fallas de red o de sesión', async () => {
    const alRechazo = vi.fn()
    const dejar = escucharRechazos(alRechazo)
    const [ok, rechazo] = interceptores.use.mock.calls[0] as unknown as [undefined, (e: AxiosError) => Promise<never>]
    expect(ok).toBeUndefined()

    for (const status of [400, 403, 409, 422]) {
      const e = error(status, '/api/v1/artworks/')
      // El error sigue su camino: la pantalla lo muestra como siempre
      await expect(rechazo(e)).rejects.toBe(e)
    }
    expect(alRechazo).toHaveBeenCalledTimes(4)

    await expect(rechazo(error(409, '/api/v1/pilot/ABC234/start/'))).rejects.toBeInstanceOf(AxiosError)
    await expect(rechazo(error(401, '/api/v1/me/'))).rejects.toBeInstanceOf(AxiosError)
    await expect(rechazo(error(500, '/api/v1/artworks/'))).rejects.toBeInstanceOf(AxiosError)
    await expect(rechazo(error(null, '/api/v1/artworks/'))).rejects.toBeInstanceOf(AxiosError)
    // Sin la configuración de la petición igual se cuenta por el código
    await expect(rechazo(error(400))).rejects.toBeInstanceOf(AxiosError)
    expect(alRechazo).toHaveBeenCalledTimes(5)

    dejar()
    expect(interceptores.eject).toHaveBeenCalledWith(7)
  })
})
