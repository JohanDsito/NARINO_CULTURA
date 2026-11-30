import { afterEach, beforeEach, describe, expect, it, vi } from 'vitest'
import type { ReactElement } from 'react'
import { act, fireEvent, render, screen, within } from '@testing-library/react'
import { QueryClient, QueryClientProvider } from '@tanstack/react-query'
import { createMemoryRouter, RouterProvider, type RouteObject } from 'react-router-dom'

import { AppLayout } from '@/components/layout/app-layout'
import { ErrorRuta } from '@/components/layout/error-ruta'
import { registrarRutas } from '@/router/precarga'
import estilos from '@/index.css?raw'

vi.mock('@/components/layout/navbar', () => ({ Navbar: () => <nav>barra-navegacion</nav> }))
vi.mock('@/components/ai/chatbot-widget', () => ({ ChatbotWidget: () => <div>chat</div> }))

/** Promesa que la prueba resuelve cuando quiere: simula un chunk que todavía viene por la red. */
function diferida<T>() {
  let resolver!: (valor: T) => void
  const promesa = new Promise<T>((r) => {
    resolver = r
  })
  return { promesa, resolver }
}

function montar(hijos: RouteObject[], inicial = '/') {
  const router = createMemoryRouter([{ path: '/', element: <AppLayout />, children: hijos }], {
    initialEntries: [inicial],
  })
  const { unmount } = render(
    <QueryClientProvider client={new QueryClient()}>
      <RouterProvider router={router} />
    </QueryClientProvider>,
  )
  return Object.assign(router, { unmount })
}

/** Los enlaces de la página de prueba (el pie también tiene «Artistas»). */
const enPagina = () => within(screen.getByRole('main'))

const paginas: RouteObject[] = [
  { index: true, element: <p>inicio</p> },
  { path: 'a', element: <p>pagina-a</p> },
  { path: 'b', element: <p>pagina-b</p> },
]

let scrollTo: ReturnType<typeof vi.fn>

beforeEach(() => {
  // jsdom no implementa scrollTo
  scrollTo = vi.fn()
  vi.stubGlobal('scrollTo', scrollTo)
})

afterEach(() => {
  vi.restoreAllMocks()
  vi.unstubAllGlobals()
  registrarRutas([])
  sessionStorage.clear()
})

describe('AppLayout', () => {
  it('compone barra, contenido de la ruta, pie y chat', () => {
    montar(paginas)
    expect(screen.getByText('barra-navegacion')).toBeInTheDocument()
    expect(screen.getByText('inicio')).toBeInTheDocument()
    expect(screen.getByText('chat')).toBeInTheDocument()
    expect(screen.getByText('Un proyecto de UCC y Corpocarnaval')).toBeInTheDocument()
    // main reserva una pantalla: el pie no sube mientras llega el contenido
    expect(screen.getByRole('main')).toHaveClass('min-h-[100dvh]')
  })

  it('cada página nueva empieza arriba con un salto instantáneo, no suave', async () => {
    const router = montar(paginas)
    scrollTo.mockClear()

    await act(() => router.navigate('/a'))

    expect(screen.getByText('pagina-a')).toBeInTheDocument()
    // scrollTo(0, 0) sin opciones sigue el scroll-behavior de html, que no es suave (ver index.css)
    expect(scrollTo).toHaveBeenCalledWith(0, 0)
    expect(estilos).not.toMatch(/scroll-behavior:\s*smooth/)
  })

  it('al volver atrás recupera la posición que tenía la página', async () => {
    const router = montar(paginas)
    await act(() => router.navigate('/a'))
    vi.stubGlobal('scrollY', 640)
    await act(() => router.navigate('/b'))
    scrollTo.mockClear()

    await act(() => router.navigate(-1))

    expect(screen.getByText('pagina-a')).toBeInTheDocument()
    expect(scrollTo).toHaveBeenCalledWith(0, 640)
  })
})

describe('Barra de progreso y cambio de página', () => {
  it('mientras llega la página siguiente la anterior sigue en pantalla y arriba se ve una barra fina', async () => {
    const chunk = diferida<{ element: ReactElement }>()
    const router = montar([...paginas, { path: 'lenta', lazy: () => chunk.promesa }])
    expect(screen.queryByRole('progressbar')).not.toBeInTheDocument()

    act(() => {
      void router.navigate('/lenta')
    })

    const barra = await screen.findByRole('progressbar', { name: 'Cargando la página' })
    expect(barra).toHaveClass('animate-progreso', 'origin-left')
    expect(screen.getByText('inicio')).toBeInTheDocument()
    expect(screen.queryByRole('status')).not.toBeInTheDocument()

    await act(async () => chunk.resolver({ element: <p>pagina-lenta</p> }))

    expect(await screen.findByText('pagina-lenta')).toBeInTheDocument()
    expect(screen.queryByRole('progressbar')).not.toBeInTheDocument()
    expect(screen.queryByText('inicio')).not.toBeInTheDocument()
  })

  it('la primera página no se anima (LCP) y cada cambio reinicia el fundido alternando dos keyframes', async () => {
    const router = montar(paginas)
    const envoltura = () => screen.getByText(/^(inicio|pagina-a|pagina-b)$/).parentElement as HTMLElement
    expect(envoltura()).not.toHaveAttribute('class')

    await act(() => router.navigate('/a'))
    expect(envoltura()).toHaveClass('motion-safe:animate-aparecer')

    await act(() => router.navigate('/b'))
    expect(envoltura()).toHaveClass('motion-safe:animate-aparecer-otra')

    await act(() => router.navigate('/a'))
    expect(envoltura()).toHaveClass('motion-safe:animate-aparecer')

    // Cambiar solo la búsqueda no es una página nueva
    await act(() => router.navigate('/a?orden=precio'))
    expect(envoltura()).toHaveClass('motion-safe:animate-aparecer')
  })
})

describe('Precarga de rutas', () => {
  function rutasConChunk() {
    const lazy = vi.fn(async () => ({ element: <p>pagina-precargada</p> }))
    const hijos: RouteObject[] = [...paginas, { path: 'artists', lazy }]
    registrarRutas([{ path: '/', children: hijos }])
    return { lazy, hijos }
  }

  it('el puntero, el foco o el toque sobre un enlace descargan el chunk una sola vez', () => {
    const { lazy, hijos } = rutasConChunk()
    montar([...hijos, { path: 'x', element: <a href="/artists">Artistas</a> }], '/x')
    const enlace = enPagina().getByRole('link', { name: 'Artistas' })

    fireEvent.pointerOver(enlace)
    fireEvent.focusIn(enlace)
    fireEvent.pointerDown(enlace)

    expect(lazy).toHaveBeenCalledTimes(1)
  })

  it('no hace nada fuera de un enlace, con enlaces a otro sitio ni con rutas sin chunk', () => {
    const { lazy, hijos } = rutasConChunk()
    montar(
      [
        ...hijos,
        {
          path: 'x',
          element: (
            <div>
              <span>texto</span>
              <a href="https://www.instagram.com/artists">Instagram</a>
              <a href="/a">A</a>
            </div>
          ),
        },
      ],
      '/x',
    )

    fireEvent.pointerOver(screen.getByText('texto'))
    fireEvent.pointerOver(enPagina().getByRole('link', { name: 'Instagram' }))
    fireEvent.pointerOver(enPagina().getByRole('link', { name: 'A' }))
    fireEvent.pointerOver(document)

    expect(lazy).not.toHaveBeenCalled()
  })

  it('si la descarga falla la olvida y la vuelve a intentar en el siguiente gesto', async () => {
    const lazy = vi
      .fn<() => Promise<{ element: ReactElement }>>()
      .mockRejectedValueOnce(new Error('sin red'))
      .mockResolvedValue({ element: <p>ok</p> })
    registrarRutas([{ path: '/artists', lazy }])
    montar([...paginas, { path: 'x', element: <a href="/artists">Artistas</a> }], '/x')
    const enlace = enPagina().getByRole('link', { name: 'Artistas' })

    fireEvent.pointerOver(enlace)
    await act(async () => {})
    fireEvent.pointerOver(enlace)

    expect(lazy).toHaveBeenCalledTimes(2)
  })

  it('el pie precarga sus rutas cuando llega a la pantalla', () => {
    const { lazy, hijos } = rutasConChunk()
    const observados: Element[] = []
    let avisar: (entries: Partial<IntersectionObserverEntry>[]) => void = () => {}
    const desconectar = vi.fn()
    vi.stubGlobal(
      'IntersectionObserver',
      class {
        constructor(cb: typeof avisar) {
          avisar = cb
        }
        observe(el: Element) {
          observados.push(el)
        }
        disconnect = desconectar
      },
    )
    montar(hijos)
    expect(observados[0]).toHaveAccessibleName('Enlaces del sitio')

    act(() => avisar([{ isIntersecting: false }]))
    expect(lazy).not.toHaveBeenCalled()

    act(() => avisar([{ isIntersecting: true }]))
    expect(lazy).toHaveBeenCalledTimes(1)
    expect(desconectar).toHaveBeenCalled()
  })

  it('sin IntersectionObserver el pie no precarga nada', () => {
    const { lazy, hijos } = rutasConChunk()
    vi.stubGlobal('IntersectionObserver', undefined)
    montar(hijos)
    expect(lazy).not.toHaveBeenCalled()
  })
})

describe('ErrorRuta', () => {
  beforeEach(() => {
    vi.spyOn(console, 'error').mockImplementation(() => {})
  })
  afterEach(() => vi.restoreAllMocks())

  function conError(hija: RouteObject) {
    return montar([{ errorElement: <ErrorRuta />, children: [...paginas, hija] }])
  }

  it('si el chunk de la página no llega, avisa dentro del layout: barra y pie siguen', async () => {
    const router = conError({ path: 'rota', lazy: () => Promise.reject(new Error('Failed to fetch dynamically imported module')) })

    await act(() => router.navigate('/rota'))

    expect(screen.getByText('Algo salió mal')).toBeInTheDocument()
    expect(screen.getByText('Failed to fetch dynamically imported module')).toBeInTheDocument()
    expect(screen.getByText('barra-navegacion')).toBeInTheDocument()
    expect(screen.getByText('Un proyecto de UCC y Corpocarnaval')).toBeInTheDocument()
    expect(console.error).toHaveBeenCalledWith('[ErrorRuta]', expect.any(Error))
  })

  it('muestra el estado de una respuesta de error y el texto de lo que no es un Error', async () => {
    const router = conError({
      path: 'respuesta',
      loader: () => {
        throw new Response('', { status: 404, statusText: 'Not Found' })
      },
      element: <p>nunca</p>,
    })
    await act(() => router.navigate('/respuesta'))
    expect(screen.getByText('404 Not Found')).toBeInTheDocument()

    const otro = conError({
      path: 'texto',
      loader: () => {
        throw 'sin conexión'
      },
      element: <p>nunca</p>,
    })
    await act(() => otro.navigate('/texto'))
    expect(screen.getAllByText('sin conexión')).toHaveLength(1)
  })

  it('"Recargar página" recarga la ventana', async () => {
    const reload = vi.fn()
    vi.stubGlobal('location', { ...window.location, reload })
    const router = conError({ path: 'rota', lazy: () => Promise.reject(new Error('x')) })
    await act(() => router.navigate('/rota'))
    fireEvent.click(screen.getByRole('button', { name: 'Recargar página' }))
    expect(reload).toHaveBeenCalled()
  })
})
