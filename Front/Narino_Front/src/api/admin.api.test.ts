import { describe, it, expect, beforeEach, vi } from 'vitest'

import axiosInstance from './axiosInstance'
import { approveAuction, createAdminUser, listAdminUsers, rejectAuction, updateAdminUser } from './admin.api'

vi.mock('@/api/axiosInstance', () => ({
  default: { get: vi.fn(), patch: vi.fn(), post: vi.fn() },
}))

const mockedAxios = vi.mocked(axiosInstance)

describe('admin.api usuarios', () => {
  beforeEach(() => vi.clearAllMocks())

  it('lista sin filtros enviando parámetros vacíos', async () => {
    mockedAxios.get.mockResolvedValueOnce({ data: [] })
    await listAdminUsers()
    expect(mockedAxios.get).toHaveBeenCalledWith('/api/v1/admin/users/', { params: {} })
  })

  it('la búsqueda viaja recortada y no viaja si solo tiene espacios', async () => {
    mockedAxios.get.mockResolvedValue({ data: [] })
    await listAdminUsers({ search: '  ana pérez  ' })
    expect(mockedAxios.get).toHaveBeenLastCalledWith('/api/v1/admin/users/', { params: { search: 'ana pérez' } })
    await listAdminUsers({ search: '   ' })
    expect(mockedAxios.get).toHaveBeenLastCalledWith('/api/v1/admin/users/', { params: {} })
  })

  it('traduce los filtros de rol y estado a los parámetros del backend', async () => {
    mockedAxios.get.mockResolvedValueOnce({
      data: [{ id: 'u1', email: 'a@test.com', first_name: 'A', last_name: 'B', role: 'ARTISTA', is_active: false }],
    })
    const users = await listAdminUsers({ role: 'artist', is_active: false })
    expect(mockedAxios.get).toHaveBeenCalledWith('/api/v1/admin/users/', {
      params: { role: 'ARTISTA', is_active: 'false' },
    })
    expect(users[0].role).toBe('artist')
  })

  it('RF34: crea una cuenta con el rol del backend y el teléfono vacío por defecto', async () => {
    mockedAxios.post.mockResolvedValue({ data: { id: 'n1', email: 'g@test.com', role: 'GESTOR_CULTURAL' } })
    const user = await createAdminUser({ email: 'g@test.com', first_name: 'Gina', last_name: 'Paz', role: 'cultural_manager' })
    expect(mockedAxios.post).toHaveBeenCalledWith('/api/v1/admin/users/', {
      email: 'g@test.com', first_name: 'Gina', last_name: 'Paz', role: 'GESTOR_CULTURAL', phone: '',
    })
    expect(user.role).toBe('cultural_manager')
    await createAdminUser({ email: 'a@test.com', first_name: 'A', last_name: 'B', role: 'admin', phone: '3001234567' })
    expect(mockedAxios.post).toHaveBeenLastCalledWith('/api/v1/admin/users/', expect.objectContaining({ role: 'ADMINISTRADOR', phone: '3001234567' }))
  })

  it('cambia el rol con PATCH usando el valor del backend', async () => {
    mockedAxios.patch.mockResolvedValueOnce({ data: { id: 'u1', role: 'GESTOR_CULTURAL', is_active: true } })
    const user = await updateAdminUser('u1', { role: 'cultural_manager' })
    expect(mockedAxios.patch).toHaveBeenCalledWith('/api/v1/admin/users/u1/', { role: 'GESTOR_CULTURAL' })
    expect(user.role).toBe('cultural_manager')
  })

  it('suspende y restaura con is_active', async () => {
    mockedAxios.patch.mockResolvedValue({ data: { id: 'u1', role: 'COMPRADOR', is_active: false } })
    await updateAdminUser('u1', { is_active: false })
    expect(mockedAxios.patch).toHaveBeenLastCalledWith('/api/v1/admin/users/u1/', { is_active: false })
    await updateAdminUser('u1', { is_active: true })
    expect(mockedAxios.patch).toHaveBeenLastCalledWith('/api/v1/admin/users/u1/', { is_active: true })
  })
})

describe('admin.api subastas', () => {
  beforeEach(() => vi.clearAllMocks())

  it('aprueba y rechaza con las acciones dedicadas del backend', async () => {
    mockedAxios.post.mockResolvedValue({ data: { detail: 'ok' } })
    expect(await approveAuction('a1')).toEqual({ detail: 'ok' })
    expect(mockedAxios.post).toHaveBeenLastCalledWith('/api/v1/auctions/a1/approve/')
    expect(await rejectAuction('a1')).toEqual({ detail: 'ok' })
    expect(mockedAxios.post).toHaveBeenLastCalledWith('/api/v1/auctions/a1/reject/')
  })
})
