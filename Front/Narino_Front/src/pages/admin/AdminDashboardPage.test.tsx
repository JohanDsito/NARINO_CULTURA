import { describe, it, expect, vi, beforeEach } from 'vitest'
import { fireEvent, screen, waitFor, within } from '@testing-library/react'

import {
  getAdminMetrics,
  getAdminTransactions,
  getPendingArtworks,
  getPendingEvents,
  type AdminTransaction,
} from '@/api/admin.api'
import type { Event } from '@/api/events.api'
import { getAuctions } from '@/api/auctions.api'
import type { Auction } from '@/types'
import AdminDashboardPage from '@/pages/admin/AdminDashboardPage'
import { renderWithProviders } from '@/test/render'
import { getButton } from '@/test/queries'

vi.mock('@/api/admin.api', () => ({
  getAdminMetrics: vi.fn(),
  getPendingArtworks: vi.fn(),
  getPendingEvents: vi.fn(),
  getAdminTransactions: vi.fn(),
}))

vi.mock('@/api/auctions.api', () => ({ getAuctions: vi.fn() }))

const mockedAuctions = vi.mocked(getAuctions)
const mockedMetrics = vi.mocked(getAdminMetrics)
const mockedArtworks = vi.mocked(getPendingArtworks)
const mockedEvents = vi.mocked(getPendingEvents)
const mockedTx = vi.mocked(getAdminTransactions)

function ev(i: number): Event {
  return {
    id: `e${i}`,
    title: `Evento ${i}`,
    description: '',
    event_type: 'CONCIERTO',
    start_date: '2026-05-10T10:00:00Z',
    end_date: '2026-05-10T12:00:00Z',
    location: 'Pasto',
    is_published: false,
    organizer: { id: 'u1', first_name: 'O', last_name: 'P' },
    created_at: '',
    updated_at: '',
  }
}
const art = (i: number) => ({ id: `p${i}`, title: `Obra ${i}`, artist_slug: `artista-${i}`, price: '50000', created_at: '' })

const subasta = (i: number, extra: Partial<Auction> = {}) =>
  ({ id: `s${i}`, artwork_title: `Subasta ${i}`, artist_name: 'Ana', base_price: '200000', ...extra }) as Auction

function tx(overrides: Partial<AdminTransaction>): AdminTransaction {
  return {
    id: 'abcdef12-0000',
    order_id: 'o1',
    buyer_email: 'x@test.com',
    amount: '1000',
    currency: 'COP',
    status: 'APROBADO',
    total_amount: '90000.00',
    order_type: 'COMPRA_DIRECTA',
    order_status: 'PAGADO',
    wompi_transaction_id: 'w1',
    refund_reason: '',
    refund_reference: '',
    refunded_at: null,
    refunded_by: '',
    created_at: '2026-04-01T10:00:00Z',
    ...overrides,
  }
}

describe('AdminDashboardPage', () => {
  beforeEach(() => {
    vi.clearAllMocks()
    mockedMetrics.mockResolvedValue({
      total_users: 120,
      total_artworks: 45,
      total_transactions: 9,
      new_users_last_30_days: 7,
      revenue_last_30_days: '1500000',
    })
    mockedArtworks.mockResolvedValue([art(1)])
    mockedEvents.mockResolvedValue([ev(1)])
    mockedTx.mockResolvedValue([tx({})])
    mockedAuctions.mockResolvedValue([])
  })

  it('muestra las métricas, cada una enlazada a su sección', async () => {
    renderWithProviders(<AdminDashboardPage />)
    expect(await screen.findByText('120')).toBeInTheDocument()
    expect(screen.getByText('45')).toBeInTheDocument()
    expect(screen.getByText('9')).toBeInTheDocument()
    expect(screen.getByText('7')).toBeInTheDocument()
    expect(screen.getByText(/1\.500\.000/)).toBeInTheDocument()
    // closest('a') en vez de getByRole('link'): calcular el nombre accesible de toda la página tardaba más de 20 s con carga
    expect(screen.getByText('Usuarios totales').closest('a')).toHaveAttribute('href', '/admin/users')
    expect(screen.getByText('Obras publicadas').closest('a')).toHaveAttribute('href', '/admin/artworks')
    expect(screen.getByText('Transacciones').closest('a')).toHaveAttribute('href', '/admin/transactions')
    expect(screen.getByText('Nuevos usuarios (30d)').closest('a')).toHaveAttribute('href', '/admin/users')
    expect(screen.getByText('Ingresos (30d)').closest('a')).toHaveAttribute('href', '/admin/transactions')
    // Ya no hay un «Estado de la plataforma» que siempre decía «Operativo» sin consultar nada
    expect(screen.queryByText('Operativo')).not.toBeInTheDocument()
  })

  it('mientras no hay métricas muestra guiones', () => {
    mockedMetrics.mockReturnValue(new Promise(() => {}))
    renderWithProviders(<AdminDashboardPage />)
    expect(screen.getAllByText('—').length).toBeGreaterThanOrEqual(5)
  })

  it('ingresos con valor no numérico o nulo se muestran como guion', async () => {
    mockedMetrics.mockResolvedValue({
      total_users: 1, total_artworks: 1, total_transactions: 1, new_users_last_30_days: 1,
      revenue_last_30_days: 'n/a',
    })
    renderWithProviders(<AdminDashboardPage />)
    const card = (await screen.findByText('Ingresos (30d)')).closest('div')!.parentElement!
    expect(within(card).getByText('—')).toBeInTheDocument()
  })

  it('pendientes: cuenta, lista hasta tres y ofrece "Ver N más" cuando hay más', async () => {
    mockedEvents.mockResolvedValue([ev(1), ev(2), ev(3), ev(4), ev(5)])
    mockedArtworks.mockResolvedValue([art(1), art(2), art(3), art(4)])
    renderWithProviders(<AdminDashboardPage />)
    expect(await screen.findByText('Evento 3')).toBeInTheDocument()
    expect(screen.queryByText('Evento 4')).not.toBeInTheDocument()
    expect(screen.getByText('Ver 2 más →')).toHaveAttribute('href', '/admin/events')
    expect(screen.getByText('Ver 1 más →')).toHaveAttribute('href', '/admin/artworks')
    expect(screen.getByText(/artista-1 · \$\s?50\.000/)).toBeInTheDocument()
    expect(screen.getAllByText(/Concierto · Pasto · 10 may 2026/i)).toHaveLength(3)
    // Cada cola lleva su contador
    expect(screen.getByText('5', { selector: 'span.bg-oro-fill' })).toBeInTheDocument()
    expect(screen.getByText('4', { selector: 'span.bg-oro-fill' })).toBeInTheDocument()
  })

  it('las subastas por aprobar también están en «Por revisar», venga la lista paginada o no', async () => {
    mockedAuctions.mockResolvedValue({ count: 2, next: null, previous: null, results: [subasta(1), subasta(2, { artwork_title: undefined, artist_name: undefined })] })
    renderWithProviders(<AdminDashboardPage />)
    expect(await screen.findByText('Subasta 1')).toBeInTheDocument()
    expect(screen.getByText(/Ana · base \$\s?200\.000/)).toBeInTheDocument()
    expect(screen.getByText('Obra sin título')).toBeInTheDocument()
    expect(screen.getByText(/— · base/)).toBeInTheDocument()
    expect(mockedAuctions).toHaveBeenCalledWith({ status: 'PENDIENTE' })
    expect(screen.getByText('Revisar', { selector: 'a[href="/admin/auctions"]' })).toBeInTheDocument()
  })

  it('sin pendientes ni transacciones muestra los textos de vacío', async () => {
    mockedEvents.mockResolvedValue([])
    mockedArtworks.mockResolvedValue([])
    mockedTx.mockResolvedValue([])
    renderWithProviders(<AdminDashboardPage />)
    expect(await screen.findByText('No hay eventos pendientes')).toBeInTheDocument()
    expect(screen.getByText('No hay obras pendientes')).toBeInTheDocument()
    expect(screen.getByText('No hay subastas pendientes')).toBeInTheDocument()
    expect(screen.getByText('No hay transacciones registradas.')).toBeInTheDocument()
  })

  it('transacciones recientes: tipo, total, fecha y solo las 6 primeras', async () => {
    mockedTx.mockResolvedValue([
      tx({ id: 'tx-1', order_id: 'aaaaaaaa-1', order_type: 'SUBASTA', total_amount: '', created_at: '' }),
      ...[2, 3, 4, 5, 6, 7].map((i) => tx({ id: `tx-${i}`, order_id: `bbbbbbb${i}-x` })),
    ])
    renderWithProviders(<AdminDashboardPage />)
    expect(await screen.findByText('#AAAAAAAA')).toBeInTheDocument()
    expect(screen.getByText(/^Subasta · —$/)).toBeInTheDocument()
    expect(screen.getAllByText(/^Directa · 1 abr 2026$/)).toHaveLength(5)
    expect(screen.queryByText('#BBBBBBB7')).not.toBeInTheDocument()
    expect(screen.getAllByText('—').length).toBeGreaterThanOrEqual(1)
    expect(screen.getAllByText(/90\.000/)).toHaveLength(5)
  })

  it('"Actualizar" vuelve a consultar todo', async () => {
    renderWithProviders(<AdminDashboardPage />)
    await screen.findByText('120')
    await waitFor(() => expect(getButton(/Actualizar/)).toBeEnabled())
    fireEvent.click(getButton(/Actualizar/))
    await waitFor(() => expect(mockedMetrics).toHaveBeenCalledTimes(2))
    expect(mockedArtworks).toHaveBeenCalledTimes(2)
    expect(mockedEvents).toHaveBeenCalledTimes(2)
    expect(mockedTx).toHaveBeenCalledTimes(2)
    expect(mockedAuctions).toHaveBeenCalledTimes(2)
  })

  it('transacciones recientes: el estado de pago aprobado se muestra como "Aprobado", no crudo', async () => {
    renderWithProviders(<AdminDashboardPage />)
    expect(await screen.findByText('Aprobado')).toBeInTheDocument()
    expect(screen.queryByText('APROBADO')).not.toBeInTheDocument()
  })

  it('transacciones recientes: la columna Orden muestra el id de la orden, no el de la transacción', async () => {
    mockedTx.mockResolvedValue([tx({ id: 'tx000000-aaaa', order_id: 'ord98765-bbbb' })])
    renderWithProviders(<AdminDashboardPage />)
    expect(await screen.findByText('#ORD98765')).toBeInTheDocument()
    expect(screen.queryByText('#TX000000')).not.toBeInTheDocument()
  })

  it('con un estado de orden conocido usa su etiqueta', async () => {
    mockedTx.mockResolvedValue([tx({ status: 'PENDIENTE' })])
    renderWithProviders(<AdminDashboardPage />)
    expect(await screen.findByText('Pendiente')).toBeInTheDocument()
  })

  it('con un estado de pago desconocido lo muestra tal cual', async () => {
    mockedTx.mockResolvedValue([tx({ status: 'EN_DISPUTA' as AdminTransaction['status'] })])
    renderWithProviders(<AdminDashboardPage />)
    expect(await screen.findByText('EN_DISPUTA')).toBeInTheDocument()
  })
})
