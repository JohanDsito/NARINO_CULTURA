import { beforeEach, describe, expect, it, vi } from 'vitest'
import { renderHook, waitFor } from '@testing-library/react'

import { registerWorkView } from '@/api/musicians.api'
import { useWorkViewCounter } from '@/hooks/useWorkViewCounter'
import { useAuthStore } from '@/store/authStore'

vi.mock('@/api/musicians.api', () => ({ registerWorkView: vi.fn() }))
const mockedRegister = vi.mocked(registerWorkView)

beforeEach(() => {
  vi.clearAllMocks()
  sessionStorage.clear()
  useAuthStore.setState({ isAuthenticated: true })
  mockedRegister.mockResolvedValue(undefined)
})

describe('useWorkViewCounter', () => {
  it('cuenta una vista por obra en la sesión del navegador', () => {
    const { result } = renderHook(() => useWorkViewCounter())
    result.current('w1')
    result.current('w1')
    result.current('w2')
    expect(mockedRegister.mock.calls).toEqual([['w1'], ['w2']])
    expect(JSON.parse(sessionStorage.getItem('nc_vistas_obras')!)).toEqual(['w1', 'w2'])
  })

  it('sin sesión no cuenta nada', () => {
    useAuthStore.setState({ isAuthenticated: false })
    const { result } = renderHook(() => useWorkViewCounter())
    result.current('w1')
    expect(mockedRegister).not.toHaveBeenCalled()
  })

  it('si el servidor falla, quita la marca y la próxima apertura vuelve a intentar', async () => {
    mockedRegister.mockRejectedValueOnce(new Error('500'))
    const { result } = renderHook(() => useWorkViewCounter())
    result.current('w1')
    await waitFor(() => expect(JSON.parse(sessionStorage.getItem('nc_vistas_obras')!)).toEqual([]))
    result.current('w1')
    expect(mockedRegister).toHaveBeenCalledTimes(2)
  })

  it('un valor guardado dañado no rompe el contador', () => {
    sessionStorage.setItem('nc_vistas_obras', '{no es json')
    const { result } = renderHook(() => useWorkViewCounter())
    result.current('w1')
    expect(mockedRegister).toHaveBeenCalledWith('w1')
  })
})
