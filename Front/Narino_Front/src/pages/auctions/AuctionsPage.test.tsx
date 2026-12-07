import { describe, it, expect, vi, beforeEach } from 'vitest'
import { fireEvent, screen, waitFor } from '@testing-library/react'

import { getAuctions } from '@/api/auctions.api'
import AuctionsPage from '@/pages/auctions/AuctionsPage'
import { paginated } from '@/test/fixtures'
import { renderWithProviders } from '@/test/render'
import type { Auction, AuctionStatus, User } from '@/types'
import { getButton, getLink } from '@/test/queries'
import { useAuthStore } from '@/store/authStore'

vi.mock('@/api/auctions.api', () => ({ getAuctions: vi.fn() }))
const mockedGet = vi.mocked(getAuctions)

function makeAuction(id: string, status: AuctionStatus, base: string, current: string): Auction {
  return {
    id,
    artwork: 'a',
    seller: 's',
    base_price: base,
    current_price: current,
    highest_bidder: null,
    status,
    starts_at: '2026-01-01T00:00:00Z',
    ends_at: new Date(Date.now() + 3 * 24 * 3600 * 1000).toISOString(),
    winner: null,
    created_at: '',
    updated_at: '',
  }
}

describe('AuctionsPage', () => {
  beforeEach(() => {
    vi.clearAllMocks()
    useAuthStore.setState({ user: null, isAuthenticated: false })
  })

  it('lista las subastas en curso con precios, enlace y tiempo de cierre', async () => {
    mockedGet.mockResolvedValue(paginated([makeAuction('s1', 'ACTIVA', '100000', '250000')]))
    const { container } = renderWithProviders(<AuctionsPage />)
    expect(container.querySelectorAll('.animate-pulse')).toHaveLength(6)
    expect(await screen.findByText('En curso', { selector: 'span, div' })).toBeInTheDocument()
    expect(screen.getByText(/100\.000/)).toBeInTheDocument()
    expect(screen.getByText(/250\.000/)).toBeInTheDocument()
    expect(screen.getByText(/Cierra/)).toBeInTheDocument()
    // El enlace de la subasta; los otros dos son las pestañas Tienda | Subastas (V-0033)
    const pestanas = screen.getByRole('navigation', { name: 'Tienda y subastas' })
    const enlaces = screen.getAllByRole('link').filter((enlace) => !pestanas.contains(enlace))
    expect(enlaces.map((enlace) => enlace.getAttribute('href'))).toEqual(['/auctions/s1'])
    expect(mockedGet).toHaveBeenCalledWith({ status: 'ACTIVA', page_size: 20 })
  })

  it('cada tarjeta muestra la foto, el título y el artista de la obra que se subasta', async () => {
    mockedGet.mockResolvedValue(
      paginated([
        {
          ...makeAuction('s1', 'ACTIVA', '100000', '250000'),
          artwork_title: 'Carroza del Sol',
          artist_name: 'Vera Paz',
          artwork_image_url: 'https://img.test/carroza.jpg',
        },
        makeAuction('s2', 'ACTIVA', '1000', '2000'),
      ]),
    )
    renderWithProviders(<AuctionsPage />)
    expect(await screen.findByRole('heading', { name: 'Carroza del Sol' })).toBeInTheDocument()
    expect(screen.getByText('de Vera Paz')).toBeInTheDocument()
    expect(screen.getByRole('img', { name: 'Carroza del Sol' })).toHaveAttribute('src', 'https://img.test/carroza.jpg')
    // Sin datos de la obra: un recuadro con el tinte de la sección, «Obra sin título» y sin línea de artista
    expect(screen.getByRole('heading', { name: 'Obra sin título' })).toBeInTheDocument()
    expect(screen.getByRole('img', { name: 'Obra en subasta' }).tagName).toBe('DIV')
    expect(screen.getAllByText(/^de /)).toHaveLength(1)
  })

  it('cambia de pestaña a finalizadas y canceladas con su etiqueta y sin hora de cierre', async () => {
    mockedGet.mockResolvedValue(paginated([]))
    renderWithProviders(<AuctionsPage />)
    expect(await screen.findByText('No hay subastas activas en este momento.')).toBeInTheDocument()

    mockedGet.mockResolvedValue([makeAuction('s2', 'CERRADA', '1000', '2000')])
    fireEvent.click(getButton('Finalizadas'))
    expect(await screen.findByText('Finalizada')).toBeInTheDocument()
    expect(mockedGet).toHaveBeenLastCalledWith({ status: 'CERRADA', page_size: 20 })
    expect(screen.queryByText(/Cierra/)).not.toBeInTheDocument()

    mockedGet.mockResolvedValue(paginated([makeAuction('s3', 'CANCELADA', '1000', '2000')]))
    fireEvent.click(getButton('Canceladas'))
    expect(await screen.findByText('Cancelada')).toBeInTheDocument()
  })

  it('el vacío nombra la pestaña activa', async () => {
    mockedGet.mockResolvedValue(paginated([]))
    renderWithProviders(<AuctionsPage />)
    await screen.findByText('No hay subastas activas en este momento.')
    fireEvent.click(getButton('Finalizadas'))
    await waitFor(() => expect(screen.getByText('No hay subastas finalizadas en este momento.')).toBeInTheDocument())
    fireEvent.click(getButton('Canceladas'))
    await waitFor(() => expect(screen.getByText('No hay subastas canceladas en este momento.')).toBeInTheDocument())
  })

  it('sin sesión no muestra accesos; con sesión, "Mi historial"; una artista también "Abrir subasta"', async () => {
    mockedGet.mockResolvedValue(paginated([]))
    const { unmount } = renderWithProviders(<AuctionsPage />)
    await screen.findByText('No hay subastas activas en este momento.')
    expect(screen.queryByText('Mi historial')).not.toBeInTheDocument()
    unmount()

    const buyer = { id: 'u', email: 'c@x.co', first_name: 'C', last_name: 'P', role: 'buyer', is_verified: true } as User
    useAuthStore.setState({ user: buyer, isAuthenticated: true })
    const second = renderWithProviders(<AuctionsPage />)
    expect(getLink('Mi historial')).toHaveAttribute('href', '/auctions/history')
    expect(screen.queryByText('Abrir subasta')).not.toBeInTheDocument()
    second.unmount()

    useAuthStore.setState({ user: { ...buyer, role: 'artist' } as User })
    renderWithProviders(<AuctionsPage />)
    expect(getLink('Abrir subasta')).toHaveAttribute('href', '/auctions/new')
  })
})
