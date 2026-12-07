import { describe, it, expect, vi, beforeEach } from 'vitest'
import { QueryClient, QueryClientProvider } from '@tanstack/react-query'
import { fireEvent, render, screen, within } from '@testing-library/react'
import { MemoryRouter, Route, Routes } from 'react-router-dom'

import { getPendingArtworks, getPendingEvents, type PendingArtwork } from '@/api/admin.api'
import { getAuctions } from '@/api/auctions.api'
import AdminLayout from '@/pages/admin/AdminLayout'
import type { Auction } from '@/types'

vi.mock('@/api/admin.api', () => ({ getPendingArtworks: vi.fn(), getPendingEvents: vi.fn() }))
vi.mock('@/api/auctions.api', () => ({ getAuctions: vi.fn() }))

const mockedArtworks = vi.mocked(getPendingArtworks)
const mockedEvents = vi.mocked(getPendingEvents)
const mockedAuctions = vi.mocked(getAuctions)

function renderAt(url: string) {
  const client = new QueryClient({ defaultOptions: { queries: { retry: false } } })
  return render(
    <QueryClientProvider client={client}>
      <MemoryRouter initialEntries={[url]}>
        <Routes>
          <Route path="/admin" element={<AdminLayout />}>
            <Route path="dashboard" element={<p>seccion:resumen</p>} />
            <Route path="users" element={<p>seccion:usuarios</p>} />
            <Route path="events" element={<p>seccion:eventos</p>} />
          </Route>
        </Routes>
      </MemoryRouter>
    </QueryClientProvider>,
  )
}

const menuLateral = () => screen.getByRole('navigation', { name: 'Panel de administración' })
const franja = () => screen.getByRole('navigation', { name: 'Secciones del panel' })

describe('AdminLayout', () => {
  beforeEach(() => {
    vi.clearAllMocks()
    mockedArtworks.mockResolvedValue([{ id: 'p1' }, { id: 'p2' }] as PendingArtwork[])
    mockedEvents.mockResolvedValue([])
    mockedAuctions.mockResolvedValue({ count: 1, next: null, previous: null, results: [{ id: 's1' } as Auction] })
  })

  it('muestra la sección dentro del marco, con el menú agrupado y la sección actual marcada', async () => {
    renderAt('/admin/users')
    expect(screen.getByText('seccion:usuarios')).toBeInTheDocument()
    const lateral = menuLateral()
    for (const grupo of ['General', 'Moderación', 'Dinero', 'Seguimiento']) {
      expect(within(lateral).getByText(grupo)).toBeInTheDocument()
    }
    const enlaces = within(lateral).getAllByRole('link')
    expect(enlaces.map((a) => a.getAttribute('href'))).toEqual([
      '/admin/dashboard',
      '/admin/users',
      '/admin/artworks',
      '/admin/events',
      '/admin/auctions',
      '/admin/transactions',
      '/admin/payouts',
      '/admin/claims',
      '/admin/notifications',
      '/admin/audit-log',
      '/admin/pilot',
    ])
    expect(within(lateral).getByRole('link', { name: 'Usuarios' })).toHaveAttribute('aria-current', 'page')
    expect(within(franja()).getByRole('link', { name: 'Usuarios' })).toHaveAttribute('aria-current', 'page')
  })

  it('las colas de moderación llevan su contador de pendientes; sin pendientes no hay contador', async () => {
    renderAt('/admin/dashboard')
    const lateral = menuLateral()
    expect(await within(lateral).findByLabelText('2 obras por revisar')).toHaveTextContent('2')
    expect(await within(lateral).findByLabelText('1 subastas por revisar')).toHaveTextContent('1')
    expect(within(lateral).queryByLabelText(/eventos por revisar/)).not.toBeInTheDocument()
    expect(mockedAuctions).toHaveBeenCalledWith({ status: 'PENDIENTE' })
  })

  it('acepta la lista de subastas sin paginar', async () => {
    mockedAuctions.mockResolvedValue([{ id: 's1' }, { id: 's2' }] as Auction[])
    renderAt('/admin/dashboard')
    expect(await within(menuLateral()).findByLabelText('2 subastas por revisar')).toBeInTheDocument()
  })

  it('al cambiar de sección la franja del celular se desliza hasta la sección abierta', () => {
    // jsdom no calcula medidas: se fijan las de la franja y la de cada enlace
    const ancho = vi.spyOn(HTMLElement.prototype, 'clientWidth', 'get').mockReturnValue(100)
    const izquierda = vi.spyOn(HTMLElement.prototype, 'offsetLeft', 'get').mockReturnValue(400)
    renderAt('/admin/users')
    const lista = within(franja()).getByRole('list')
    // 400 − (100 − 100) / 2
    expect(lista.scrollLeft).toBe(400)
    fireEvent.click(within(franja()).getByRole('link', { name: 'Eventos' }))
    expect(screen.getByText('seccion:eventos')).toBeInTheDocument()
    expect(within(franja()).getByRole('link', { name: 'Eventos' })).toHaveAttribute('aria-current', 'page')
    ancho.mockRestore()
    izquierda.mockRestore()
  })

  it('en una dirección que no es del menú la franja no se mueve', () => {
    render(
      <QueryClientProvider client={new QueryClient()}>
        <MemoryRouter initialEntries={['/admin']}>
          <Routes>
            <Route path="/admin" element={<AdminLayout />} />
          </Routes>
        </MemoryRouter>
      </QueryClientProvider>,
    )
    expect(within(franja()).getByRole('list').scrollLeft).toBe(0)
    expect(within(franja()).queryByRole('link', { current: 'page' })).not.toBeInTheDocument()
  })
})
