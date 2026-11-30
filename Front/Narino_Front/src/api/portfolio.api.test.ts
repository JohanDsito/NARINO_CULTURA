import { describe, it, expect, beforeEach, vi } from 'vitest'
import axiosInstance from './axiosInstance'
import {
  deletePortfolioItem,
  getArtistPortfolio,
  listMyPortfolio,
  reorderPortfolio,
  updatePortfolioItem,
  uploadPortfolioItem,
} from './portfolio.api'

vi.mock('./axiosInstance', () => ({
  default: { get: vi.fn(), post: vi.fn(), patch: vi.fn(), delete: vi.fn() },
}))

const mockedAxios = vi.mocked(axiosInstance)
const item = { id: 'p1', title: 'Mural' }
const MULTIPART = { headers: { 'Content-Type': 'multipart/form-data' } }

describe('portfolio.api', () => {
  beforeEach(() => vi.clearAllMocks())

  it('lee el portafolio público de un artista y el propio', async () => {
    mockedAxios.get.mockResolvedValue({ data: [item] })
    await expect(getArtistPortfolio('ana')).resolves.toEqual([item])
    expect(mockedAxios.get).toHaveBeenCalledWith('/api/v1/artists/ana/portfolio/')
    await expect(listMyPortfolio()).resolves.toEqual([item])
    expect(mockedAxios.get).toHaveBeenLastCalledWith('/api/v1/artists/me/portfolio/')
  })

  it('sube un archivo con su título y descripción en multipart', async () => {
    mockedAxios.post.mockResolvedValue({ data: item })
    const file = new File(['x'], 'foto.png', { type: 'image/png' })

    await expect(uploadPortfolioItem({ file, title: 'Mural', description: 'Pasto' })).resolves.toBe(item)

    const [url, form, config] = mockedAxios.post.mock.calls[0] as [string, FormData, unknown]
    expect(url).toBe('/api/v1/artists/me/portfolio/')
    expect(form.get('title')).toBe('Mural')
    expect(form.get('description')).toBe('Pasto')
    expect(form.get('file')).toBe(file)
    expect(config).toEqual(MULTIPART)
  })

  it('edita con JSON si no hay archivo, y con multipart si lo reemplaza', async () => {
    mockedAxios.patch.mockResolvedValue({ data: item })
    await updatePortfolioItem('p1', { title: 'Nuevo' })
    expect(mockedAxios.patch).toHaveBeenCalledWith('/api/v1/artists/me/portfolio/p1/', { title: 'Nuevo' })

    const file = new File(['x'], 'v.mp4', { type: 'video/mp4' })
    await updatePortfolioItem('p1', { file })
    const [url, form, config] = mockedAxios.patch.mock.calls[1] as [string, FormData, unknown]
    expect(url).toBe('/api/v1/artists/me/portfolio/p1/')
    expect(form.get('file')).toBe(file)
    expect(form.has('title')).toBe(false)
    expect(config).toEqual(MULTIPART)
  })

  it('borra y reordena con la lista de ids', async () => {
    mockedAxios.delete.mockResolvedValue({})
    await deletePortfolioItem('p1')
    expect(mockedAxios.delete).toHaveBeenCalledWith('/api/v1/artists/me/portfolio/p1/')

    mockedAxios.post.mockResolvedValue({ data: [item] })
    await expect(reorderPortfolio(['p2', 'p1'])).resolves.toEqual([item])
    expect(mockedAxios.post).toHaveBeenCalledWith('/api/v1/artists/me/portfolio/reorder/', { ids: ['p2', 'p1'] })
  })
})
