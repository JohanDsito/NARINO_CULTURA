import { afterEach, beforeEach, describe, expect, it, vi } from 'vitest'

import axiosInstance from './axiosInstance'
import { createPilotSession, deletePilotSession, enviarALaHoja, getPilotSessions } from './pilot.api'

vi.mock('@/api/axiosInstance', () => ({ default: { get: vi.fn(), post: vi.fn(), delete: vi.fn() } }))
const mockedAxios = vi.mocked(axiosInstance)

describe('pilot.api', () => {
  beforeEach(() => vi.clearAllMocks())
  afterEach(() => vi.unstubAllGlobals())

  it('lista, crea y borra las sesiones guiadas de la consola', async () => {
    mockedAxios.get.mockResolvedValue({ data: [{ code: 'P01' }] })
    expect(await getPilotSessions()).toEqual([{ code: 'P01' }])
    expect(mockedAxios.get).toHaveBeenCalledWith('/api/v1/admin/pilot/sessions/')

    const nueva = { code: 'P02', profile: 'Comprador' as const, client: 'Web' as const, observer: 'Johan' }
    mockedAxios.post.mockResolvedValue({ data: { code: 'P02', join_code: 'ABC234' } })
    expect(await createPilotSession(nueva)).toEqual({ code: 'P02', join_code: 'ABC234' })
    expect(mockedAxios.post).toHaveBeenCalledWith('/api/v1/admin/pilot/sessions/', nueva)

    mockedAxios.delete.mockResolvedValue({ data: null })
    await deletePilotSession('9f1c')
    expect(mockedAxios.delete).toHaveBeenCalledWith('/api/v1/admin/pilot/sessions/9f1c/')
  })

  it('envía la sesión a la hoja como texto plano, con la clave', async () => {
    const fetchMock = vi.fn().mockResolvedValue({ json: async () => ({ ok: true }) })
    vi.stubGlobal('fetch', fetchMock)
    await enviarALaHoja('https://script.test/exec', 'clave', { codigo: 'P01' })
    expect(fetchMock).toHaveBeenCalledWith('https://script.test/exec', {
      method: 'POST',
      headers: { 'Content-Type': 'text/plain;charset=utf-8' },
      body: JSON.stringify({ clave: 'clave', sesion: { codigo: 'P01' } }),
    })
  })

  it('si la hoja no acepta, lanza su motivo o uno general', async () => {
    vi.stubGlobal('fetch', vi.fn().mockResolvedValueOnce({ json: async () => ({ ok: false, error: 'Clave incorrecta.' }) })
      .mockResolvedValueOnce({ json: async () => ({ ok: false }) }))
    await expect(enviarALaHoja('u', 'c', {})).rejects.toThrow('Clave incorrecta.')
    await expect(enviarALaHoja('u', 'c', {})).rejects.toThrow('La hoja no aceptó el envío.')
  })
})
