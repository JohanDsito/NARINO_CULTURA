import { afterEach, describe, expect, it, vi } from 'vitest'
import { act, render, screen } from '@testing-library/react'

import { RenderWhenVisible } from './render-when-visible'

type Callback = (entries: { isIntersecting: boolean }[]) => void

function instalarObserver() {
  const instancias: { callback: Callback; observe: ReturnType<typeof vi.fn>; disconnect: ReturnType<typeof vi.fn>; opciones: unknown }[] = []
  class FakeObserver {
    observe = vi.fn()
    disconnect = vi.fn()
    constructor(callback: Callback, opciones: unknown) {
      instancias.push({ callback, observe: this.observe, disconnect: this.disconnect, opciones })
    }
  }
  vi.stubGlobal('IntersectionObserver', FakeObserver)
  return instancias
}

describe('RenderWhenVisible', () => {
  afterEach(() => vi.unstubAllGlobals())

  it('sin IntersectionObserver dibuja el contenido de inmediato', () => {
    render(<RenderWhenVisible fallback={<p>espera</p>}>contenido</RenderWhenVisible>)
    expect(screen.getByText('contenido')).toBeInTheDocument()
  })

  it('muestra el respaldo hasta que la sección se acerca a la pantalla, y entonces deja de observar', () => {
    const obs = instalarObserver()
    render(
      <RenderWhenVisible fallback={<p>espera</p>} rootMargin="100px">
        contenido
      </RenderWhenVisible>,
    )
    expect(screen.getByText('espera')).toBeInTheDocument()
    expect(obs[0].observe).toHaveBeenCalledTimes(1)
    expect(obs[0].opciones).toEqual({ rootMargin: '100px' })
    act(() => obs[0].callback([{ isIntersecting: false }]))
    expect(screen.queryByText('contenido')).not.toBeInTheDocument()
    act(() => obs[0].callback([{ isIntersecting: true }]))
    expect(screen.getByText('contenido')).toBeInTheDocument()
    expect(obs[0].disconnect).toHaveBeenCalled()
  })

  it('deja de observar si se desmonta antes de verse', () => {
    const obs = instalarObserver()
    const { unmount } = render(<RenderWhenVisible fallback={<p>espera</p>}>contenido</RenderWhenVisible>)
    unmount()
    expect(obs[0].disconnect).toHaveBeenCalled()
  })
})
