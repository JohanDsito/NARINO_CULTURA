import { describe, it, expect, vi, beforeEach, afterEach } from 'vitest'
import { fireEvent, screen, waitFor } from '@testing-library/react'
import { AxiosError, type AxiosResponse } from 'axios'
import { toast } from 'sonner'

import { approveAuction, rejectAuction } from '@/api/admin.api'
import { getAuctions } from '@/api/auctions.api'
import AdminAuctionsPage from '@/pages/admin/AdminAuctionsPage'
import { renderWithProviders } from '@/test/render'
import type { Auction } from '@/types'

vi.mock('@/api/admin.api', () => ({ approveAuction: vi.fn(), rejectAuction: vi.fn() }))
vi.mock('@/api/auctions.api', () => ({ getAuctions: vi.fn() }))
vi.mock('sonner', () => ({ toast: { error: vi.fn(), success: vi.fn() } }))

const mockedList = vi.mocked(getAuctions)
const mockedApprove = vi.mocked(approveAuction)
const mockedReject = vi.mocked(rejectAuction)

function auction(id: string, overrides: Partial<Auction> = {}): Auction {
  return {
    id,
    artwork: 'art-1',
    seller: 'u1',
    base_price: '150000',
    current_price: '150000',
    highest_bidder: null,
    status: 'PENDIENTE',
    starts_at: '2026-06-01T10:00:00Z',
    ends_at: '2026-06-08T10:00:00Z',
    winner: null,
    artwork_title: `Obra ${id}`,
    artwork_image_url: 'https://img.test/obra.jpg',
    artist_name: 'Lucía Paz',
    created_at: '',
    updated_at: '',
    ...overrides,
  }
}

function apiError(data: Record<string, unknown>) {
  return new AxiosError('fail', 'ERR', undefined, undefined, { status: 400, data } as AxiosResponse)
}

describe('AdminAuctionsPage', () => {
  beforeEach(() => {
    vi.clearAllMocks()
    mockedList.mockResolvedValue([auction('p1')])
  })
  afterEach(() => vi.restoreAllMocks())

  it('lista las pendientes con obra, artista, precio base y fechas', async () => {
    renderWithProviders(<AdminAuctionsPage />)
    expect(await screen.findByText('Obra p1')).toBeInTheDocument()
    expect(screen.getByText('Por: Lucía Paz')).toBeInTheDocument()
    expect(screen.getByText(/Precio base:.*150\.000/)).toBeInTheDocument()
    expect(screen.getByText(/1 jun 2026.*→.*8 jun 2026/)).toBeInTheDocument()
    expect(screen.getByAltText('Obra p1')).toBeInTheDocument()
    expect(mockedList).toHaveBeenCalledWith({ status: 'PENDIENTE' })
  })

  it('acepta la respuesta paginada y tolera datos faltantes', async () => {
    mockedList.mockResolvedValue({
      count: 1,
      next: null,
      previous: null,
      results: [auction('p2', { artwork_title: undefined, artwork_image_url: undefined, artist_name: undefined, starts_at: '' })],
    })
    renderWithProviders(<AdminAuctionsPage />)
    expect(await screen.findByText('Obra sin título')).toBeInTheDocument()
    expect(screen.getByText('Por: —')).toBeInTheDocument()
    expect(screen.queryByRole('img')).not.toBeInTheDocument()
  })

  it('sin pendientes muestra el vacío, y esqueletos mientras carga', async () => {
    mockedList.mockResolvedValue([])
    const { container } = renderWithProviders(<AdminAuctionsPage />)
    expect(container.querySelectorAll('.animate-pulse')).toHaveLength(3)
    expect(await screen.findByText('Todo al día')).toBeInTheDocument()
  })

  it('una respuesta sin resultados se trata como lista vacía', async () => {
    mockedList.mockResolvedValue({ count: 0, next: null, previous: null } as never)
    renderWithProviders(<AdminAuctionsPage />)
    expect(await screen.findByText('Todo al día')).toBeInTheDocument()
  })

  it('aprueba una subasta y avisa', async () => {
    mockedApprove.mockResolvedValue({ detail: 'ok' })
    renderWithProviders(<AdminAuctionsPage />)
    fireEvent.click(await screen.findByRole('button', { name: /Aprobar/ }))
    await waitFor(() => expect(toast.success).toHaveBeenCalledWith('Subasta aprobada y activa.'))
    expect(mockedApprove.mock.calls[0][0]).toBe('p1')
  })

  it('si aprobar falla muestra el mensaje del servidor', async () => {
    mockedApprove.mockRejectedValue(apiError({ detail: 'La subasta ya no está pendiente.' }))
    renderWithProviders(<AdminAuctionsPage />)
    fireEvent.click(await screen.findByRole('button', { name: /Aprobar/ }))
    await waitFor(() => expect(toast.error).toHaveBeenCalledWith('La subasta ya no está pendiente.'))
  })

  it('rechazar pide confirmación; cancelado no hace nada, aceptado rechaza y avisa', async () => {
    mockedReject.mockResolvedValue({ detail: 'ok' })
    const confirm = vi.spyOn(window, 'confirm').mockReturnValue(false)
    renderWithProviders(<AdminAuctionsPage />)
    fireEvent.click(await screen.findByRole('button', { name: /Rechazar/ }))
    expect(confirm).toHaveBeenCalledWith('¿Rechazar la subasta de "Obra p1"? Se cancelará y se avisará al vendedor.')
    expect(mockedReject).not.toHaveBeenCalled()
    confirm.mockReturnValue(true)
    fireEvent.click(screen.getByRole('button', { name: /Rechazar/ }))
    await waitFor(() => expect(toast.success).toHaveBeenCalledWith('Subasta rechazada; se avisó al vendedor.'))
    expect(mockedReject.mock.calls[0][0]).toBe('p1')
  })

  it('si rechazar falla muestra el mensaje del servidor', async () => {
    mockedReject.mockRejectedValue(apiError({ detail: 'No se puede rechazar.' }))
    vi.spyOn(window, 'confirm').mockReturnValue(true)
    renderWithProviders(<AdminAuctionsPage />)
    fireEvent.click(await screen.findByRole('button', { name: /Rechazar/ }))
    await waitFor(() => expect(toast.error).toHaveBeenCalledWith('No se puede rechazar.'))
  })
})
