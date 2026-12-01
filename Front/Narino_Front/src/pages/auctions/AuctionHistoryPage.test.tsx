import { beforeEach, describe, expect, it, vi } from 'vitest'
import { fireEvent, screen, waitFor } from '@testing-library/react'

import { getAuctions } from '@/api/auctions.api'
import { bidResult } from '@/utils/auctionResult'
import AuctionHistoryPage from '@/pages/auctions/AuctionHistoryPage'
import { useAuthStore } from '@/store/authStore'
import { renderWithProviders } from '@/test/render'
import { getButton, getLink } from '@/test/queries'
import type { Auction, AuctionStatus, User } from '@/types'

vi.mock('@/api/auctions.api', () => ({ getAuctions: vi.fn() }))

const mockedList = vi.mocked(getAuctions)

const BUYER = { id: 'me', email: 'c@x.co', first_name: 'Cami', last_name: 'Paz', role: 'buyer', is_verified: true } as User
const ARTIST = { ...BUYER, role: 'artist' } as User

function auction(id: string, status: AuctionStatus, extra: Partial<Auction> = {}): Auction {
  return {
    id,
    artwork: 'o',
    artwork_title: `Obra ${id}`,
    artwork_image_url: '',
    seller: 's',
    base_price: '100000',
    current_price: '150000',
    highest_bidder: null,
    status,
    starts_at: '2030-01-01T10:00:00Z',
    ends_at: '2030-01-04T10:00:00Z',
    winner: null,
    created_at: '',
    updated_at: '',
    ...extra,
  }
}

const renderPage = () => renderWithProviders(<AuctionHistoryPage />, { route: '/auctions/history', path: '/auctions/history' })

beforeEach(() => {
  vi.clearAllMocks()
  useAuthStore.setState({ user: BUYER, isAuthenticated: true })
  mockedList.mockResolvedValue([])
})

describe('bidResult: cómo le va a quien pujó', () => {
  it.each([
    [auction('1', 'CERRADA', { winner: 'me' }), 'Ganaste'],
    [auction('2', 'CERRADA', { winner: 'otra' }), 'No ganaste'],
    [auction('3', 'ACTIVA', { highest_bidder: 'me' }), 'Vas ganando'],
    [auction('4', 'ACTIVA', { highest_bidder: 'otra' }), 'Te superaron'],
  ])('%#: %s', (a, label) => {
    expect(bidResult(a, 'me')?.label).toBe(label)
  })

  it('en revisión o cancelada no hay resultado', () => {
    expect(bidResult(auction('5', 'PENDIENTE'), 'me')).toBeNull()
    expect(bidResult(auction('6', 'CANCELADA'), 'me')).toBeNull()
  })
})

describe('AuctionHistoryPage', () => {
  it('arranca en "Mis pujas", todas, y pide ?participating', async () => {
    renderPage()
    expect(screen.getByText('Mi historial de subastas')).toBeInTheDocument()
    expect(screen.getByText('Cargando tu historial…')).toBeInTheDocument()
    expect(await screen.findByText('Aún no has pujado')).toBeInTheDocument()
    expect(screen.getByText('Aquí verás las subastas en las que participes y cómo te va en cada una.')).toBeInTheDocument()
    expect(mockedList).toHaveBeenLastCalledWith({ page_size: 50, participating: true })
    expect(screen.getByRole('tab', { name: 'Mis pujas' })).toHaveAttribute('aria-selected', 'true')
    // Cada pestaña controla el panel, y el panel se nombra con la pestaña elegida (W3C, CP-W3C-021)
    const panel = screen.getByRole('tabpanel', { name: 'Mis pujas' })
    expect(screen.getByRole('tab', { name: 'Mis subastas' })).toHaveAttribute('aria-controls', panel.id)
    expect(getButton('Todas')).toHaveAttribute('aria-pressed', 'true')
    expect(screen.queryByText('Abrir subasta')).not.toBeInTheDocument()
  })

  it('"Mis subastas" pide ?mine y los filtros usan el estado y su nombre del glosario', async () => {
    renderPage()
    await screen.findByText('Aún no has pujado')
    fireEvent.click(screen.getByRole('tab', { name: 'Mis subastas' }))
    expect(await screen.findByText('No has abierto subastas')).toBeInTheDocument()
    expect(screen.getByRole('tabpanel', { name: 'Mis subastas' })).toContainElement(screen.getByText('No has abierto subastas'))
    expect(screen.getByText('Abre una con una de tus obras disponibles.')).toBeInTheDocument()
    expect(mockedList).toHaveBeenLastCalledWith({ page_size: 50, mine: true })
    const filtros = screen.getByRole('group', { name: 'Estado' })
    for (const label of ['Todas', 'En curso', 'En revisión', 'Finalizadas', 'Canceladas']) expect(filtros).toHaveTextContent(label)
    fireEvent.click(getButton('En revisión'))
    await waitFor(() => expect(mockedList).toHaveBeenLastCalledWith({ status: 'PENDIENTE', page_size: 50, mine: true }))
    expect(getButton('En revisión')).toHaveAttribute('aria-pressed', 'true')
    fireEvent.click(getButton('Todas'))
    await waitFor(() => expect(mockedList).toHaveBeenLastCalledWith({ page_size: 50, mine: true }))
  })

  it('en "Mis pujas" cada fila muestra el estado, cómo me va, el precio y lleva a la sala', async () => {
    mockedList.mockResolvedValue({
      count: 2,
      next: null,
      previous: null,
      results: [
        auction('1', 'ACTIVA', { highest_bidder: 'me', artwork_image_url: 'https://img/1.jpg' }),
        auction('2', 'CERRADA', { winner: 'otra' }),
      ],
    })
    renderPage()
    expect(await screen.findByText('Vas ganando')).toBeInTheDocument()
    expect(screen.getByText('No ganaste')).toBeInTheDocument()
    expect(getLink('Obra 1')).toHaveTextContent('En curso')
    expect(getLink('Obra 2')).toHaveTextContent('Finalizada')
    expect(getLink('Obra 1')).toHaveAttribute('href', '/auctions/1')
    expect(getLink('Obra 1').querySelector('img')).toHaveAttribute('src', 'https://img/1.jpg')
    expect(getLink('Obra 1')).toHaveTextContent(/150\.000/)
  })

  it('en "Mis subastas" no se muestra el resultado de puja', async () => {
    mockedList.mockResolvedValue([auction('3', 'ACTIVA', { highest_bidder: 'otra' })])
    renderPage()
    fireEvent.click(screen.getByRole('tab', { name: 'Mis subastas' }))
    expect(await screen.findByText('Obra 3')).toBeInTheDocument()
    await waitFor(() => expect(mockedList).toHaveBeenLastCalledWith({ page_size: 50, mine: true }))
    expect(screen.queryByText('Te superaron')).not.toBeInTheDocument()
  })

  it('un estado desconocido no tumba la fila', async () => {
    mockedList.mockResolvedValue([auction('4', 'RARA' as AuctionStatus, { artwork_title: undefined })])
    renderPage()
    expect(await screen.findByText('RARA')).toBeInTheDocument()
    expect(screen.getByText('Obra')).toBeInTheDocument()
  })

  it('si falla muestra el error y "Reintentar" vuelve a pedir', async () => {
    mockedList.mockRejectedValueOnce(new Error('500'))
    renderPage()
    expect(await screen.findByText('No pudimos cargar el historial')).toBeInTheDocument()
    fireEvent.click(getButton('Reintentar'))
    expect(await screen.findByText('Aún no has pujado')).toBeInTheDocument()
  })

  it('una artista ve "Abrir subasta"', async () => {
    useAuthStore.setState({ user: ARTIST })
    renderPage()
    expect(getLink('Abrir subasta')).toHaveAttribute('href', '/auctions/new')
  })

  it('sin usuario cargado no se cae ni inventa un resultado propio', async () => {
    useAuthStore.setState({ user: null })
    mockedList.mockResolvedValue([auction('5', 'ACTIVA', { highest_bidder: 'otra' })])
    renderPage()
    expect(await screen.findByText('Obra 5')).toBeInTheDocument()
    expect(screen.queryByText('Te superaron')).not.toBeInTheDocument()
  })
})
