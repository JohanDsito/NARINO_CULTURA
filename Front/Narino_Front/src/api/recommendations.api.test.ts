import { beforeEach, describe, expect, it, vi } from 'vitest'

import axiosInstance from './axiosInstance'
import { getRecommendations } from './recommendations.api'

vi.mock('./axiosInstance', () => ({ default: { get: vi.fn() } }))

const mockedGet = vi.mocked(axiosInstance.get)

describe('recommendations.api', () => {
  beforeEach(() => mockedGet.mockReset())

  it('manda las categorías recientes y devuelve obras y eventos', async () => {
    mockedGet.mockResolvedValue({ data: { artworks: [{ id: 'a' }], events: [{ id: 'e' }], music: [{ id: 'm' }] } })
    await expect(getRecommendations([3, 1])).resolves.toEqual({ artworks: [{ id: 'a' }], events: [{ id: 'e' }], music: [{ id: 'm' }] })
    expect(mockedGet).toHaveBeenCalledWith('/api/v1/artworks/recommendations/', { params: { categories: '3,1' } })
  })

  it('sin categorías no manda el parámetro, y una respuesta incompleta da listas vacías', async () => {
    mockedGet.mockResolvedValue({ data: {} })
    await expect(getRecommendations([])).resolves.toEqual({ artworks: [], events: [], music: [] })
    expect(mockedGet).toHaveBeenCalledWith('/api/v1/artworks/recommendations/', { params: undefined })
  })
})
