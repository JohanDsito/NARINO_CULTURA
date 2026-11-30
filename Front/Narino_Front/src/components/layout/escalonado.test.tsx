import { afterEach, beforeEach, describe, expect, it, vi } from 'vitest'
import { act, fireEvent, render, screen } from '@testing-library/react'

type Aviso = (entries: Partial<IntersectionObserverEntry>[]) => void

let avisar: Aviso
let desconectar: ReturnType<typeof vi.fn>

/** Cada prueba carga módulos nuevos: la marca de «ya hubo interacción» empieza en falso. */
async function cargar() {
  vi.resetModules()
  const { Escalonado } = await import('@/components/layout/escalonado')
  const { huboInteraccion } = await import('@/utils/primeraInteraccion')
  return { Escalonado, huboInteraccion }
}

function lista(Escalonado: Awaited<ReturnType<typeof cargar>>['Escalonado']) {
  render(
    <Escalonado className="grid gap-4">
      <p>uno</p>
      <p>dos</p>
    </Escalonado>,
  )
  return screen.getByText('uno').parentElement as HTMLElement
}

beforeEach(() => {
  avisar = () => {}
  desconectar = vi.fn()
  vi.stubGlobal(
    'IntersectionObserver',
    class {
      constructor(cb: Aviso) {
        avisar = cb
      }
      observe() {}
      disconnect = desconectar
    },
  )
})

afterEach(() => vi.unstubAllGlobals())

describe('Escalonado', () => {
  it('en la primera carga lo que ya está en pantalla no se anima (LCP)', async () => {
    const { Escalonado } = await cargar()
    const contenedor = lista(Escalonado)
    expect(contenedor).toHaveClass('grid', 'gap-4')

    act(() => avisar([{ isIntersecting: true }]))

    expect(contenedor).not.toHaveClass('nc-por-entrar')
    expect(contenedor).not.toHaveClass('nc-escalonado')
    expect(desconectar).toHaveBeenCalled()
  })

  it('lo que está bajo el pliegue espera oculto y entra escalonado al llegar a la pantalla', async () => {
    const { Escalonado } = await cargar()
    const contenedor = lista(Escalonado)

    act(() => avisar([{ isIntersecting: false }]))
    expect(contenedor).toHaveClass('nc-por-entrar')

    // Un aviso sin intersección después del primero no cambia nada
    act(() => avisar([{ isIntersecting: false }]))
    expect(contenedor).toHaveClass('nc-por-entrar')

    act(() => avisar([{ isIntersecting: true }]))
    expect(contenedor).toHaveClass('nc-escalonado')
    expect(contenedor).not.toHaveClass('nc-por-entrar')
  })

  it('después de que la persona interactúa, la lista nueva espera oculta y entra aunque ya esté en pantalla', async () => {
    const { Escalonado, huboInteraccion } = await cargar()
    expect(huboInteraccion()).toBe(false)
    fireEvent.pointerDown(window)
    expect(huboInteraccion()).toBe(true)

    const contenedor = lista(Escalonado)
    expect(contenedor).toHaveClass('nc-por-entrar')

    act(() => avisar([{ isIntersecting: true }]))
    expect(contenedor).toHaveClass('nc-escalonado')
  })

  it('el desplazamiento y el teclado también cuentan como interacción', async () => {
    const { huboInteraccion } = await cargar()
    fireEvent.scroll(window)
    expect(huboInteraccion()).toBe(true)

    const otra = await cargar()
    fireEvent.keyDown(window, { key: 'Tab' })
    expect(otra.huboInteraccion()).toBe(true)
  })

  it('sin IntersectionObserver se muestra tal cual, aunque ya haya habido interacción', async () => {
    vi.stubGlobal('IntersectionObserver', undefined)
    const { Escalonado } = await cargar()
    fireEvent.pointerDown(window)
    const contenedor = lista(Escalonado)
    expect(contenedor.className).toBe('grid gap-4')
  })
})
