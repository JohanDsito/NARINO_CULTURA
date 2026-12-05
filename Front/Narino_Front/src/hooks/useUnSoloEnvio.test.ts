import { describe, expect, it, vi } from 'vitest'
import { act, renderHook } from '@testing-library/react'

import { useUnSoloEnvio } from '@/hooks/useUnSoloEnvio'

describe('useUnSoloEnvio', () => {
  it('con dos toques seguidos manda una sola vez, y al terminar deja mandar otra', async () => {
    let responder: () => void = () => {}
    const enviar = vi
      .fn<(v: string) => Promise<void>>()
      .mockImplementationOnce(() => new Promise<void>((r) => { responder = r }))
      .mockResolvedValue(undefined)
    const { result } = renderHook(() => useUnSoloEnvio(enviar))
    let primero: Promise<void> = Promise.resolve()
    act(() => {
      primero = result.current('a')
      void result.current('b')
    })
    expect(enviar).toHaveBeenCalledTimes(1)
    await act(async () => {
      responder()
      await primero
    })
    await act(() => result.current('c'))
    expect(enviar).toHaveBeenLastCalledWith('c')
  })

  it('si falla, se puede intentar de nuevo', async () => {
    const enviar = vi.fn().mockRejectedValueOnce(new Error('caído')).mockResolvedValueOnce(undefined)
    const { result } = renderHook(() => useUnSoloEnvio(enviar))
    await act(() => result.current(1))
    await act(() => result.current(2))
    expect(enviar).toHaveBeenCalledTimes(2)
  })
})
