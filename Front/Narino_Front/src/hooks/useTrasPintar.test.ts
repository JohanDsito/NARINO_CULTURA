import { afterEach, beforeEach, describe, expect, it, vi } from 'vitest'
import { act, renderHook } from '@testing-library/react'

import { useTrasPintar } from '@/hooks/useTrasPintar'

describe('useTrasPintar', () => {
  beforeEach(() => vi.useFakeTimers({ toFake: ['setTimeout', 'clearTimeout', 'requestAnimationFrame', 'cancelAnimationFrame'] }))
  afterEach(() => vi.useRealTimers())

  it('mientras no está listo sigue en falso', () => {
    const { result } = renderHook(() => useTrasPintar(false))
    act(() => vi.runAllTimers())
    expect(result.current).toBe(false)
  })

  it('pasa a verdadero un cuadro y una tarea después de estar listo, y ahí se queda', () => {
    const { result, rerender } = renderHook(({ listo }) => useTrasPintar(listo), { initialProps: { listo: false } })
    rerender({ listo: true })
    expect(result.current).toBe(false)

    act(() => vi.advanceTimersToNextFrame())
    expect(result.current).toBe(false)
    act(() => vi.runOnlyPendingTimers())
    expect(result.current).toBe(true)

    // Ya pintado, no vuelve atrás aunque el dato se recargue
    rerender({ listo: false })
    expect(result.current).toBe(true)
  })

  it('si se desmonta antes del cuadro, no queda nada pendiente', () => {
    const cancelarCuadro = vi.spyOn(globalThis, 'cancelAnimationFrame')
    const { unmount } = renderHook(() => useTrasPintar(true))
    unmount()
    expect(cancelarCuadro).toHaveBeenCalled()
    expect(vi.getTimerCount()).toBe(0)
  })

  it('si se desmonta entre el cuadro y la tarea, cancela la tarea', () => {
    const { result, unmount } = renderHook(() => useTrasPintar(true))
    act(() => vi.advanceTimersToNextFrame())
    expect(vi.getTimerCount()).toBe(1)
    unmount()
    expect(vi.getTimerCount()).toBe(0)
    expect(result.current).toBe(false)
  })
})
