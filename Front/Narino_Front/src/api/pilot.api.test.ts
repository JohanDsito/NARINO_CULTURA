import { afterEach, beforeEach, describe, expect, it, vi } from 'vitest'

import axiosInstance from './axiosInstance'
import { enviarALaHoja, getPilotEvidence } from './pilot.api'

vi.mock('@/api/axiosInstance', () => ({ default: { get: vi.fn() } }))
const mockedAxios = vi.mocked(axiosInstance)

describe('pilot.api', () => {
  beforeEach(() => vi.clearAllMocks())
  afterEach(() => vi.unstubAllGlobals())

  it('pide la evidencia con el correo y, si hay, el inicio de la sesión', async () => {
    mockedAxios.get.mockResolvedValue({ data: { found: true, tasks: {} } })
    await getPilotEvidence('a@b.co', '2026-12-02T14:00:00Z')
    expect(mockedAxios.get).toHaveBeenLastCalledWith('/api/v1/admin/pilot/evidence/', {
      params: { email: 'a@b.co', since: '2026-12-02T14:00:00Z' },
    })
    expect(await getPilotEvidence('a@b.co', null)).toEqual({ found: true, tasks: {} })
    expect(mockedAxios.get).toHaveBeenLastCalledWith('/api/v1/admin/pilot/evidence/', { params: { email: 'a@b.co' } })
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
