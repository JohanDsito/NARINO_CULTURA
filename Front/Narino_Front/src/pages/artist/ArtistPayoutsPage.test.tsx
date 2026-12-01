import { describe, it, expect, vi, beforeEach } from 'vitest'
import { screen, within } from '@testing-library/react'

import { getMyPayouts, type MyPayouts, type Payout } from '@/api/payouts.api'
import ArtistPayoutsPage from '@/pages/artist/ArtistPayoutsPage'
import { renderWithProviders } from '@/test/render'

vi.mock('@/api/payouts.api', () => ({ getMyPayouts: vi.fn() }))
const mockedGet = vi.mocked(getMyPayouts)

function liquidacion(overrides: Partial<Payout> = {}): Payout {
  return {
    id: 'p1',
    order_id: 'o1',
    order_reference: 'ABCD1234',
    order_type: 'COMPRA_DIRECTA',
    artworks: ['Máscara', 'Volcán'],
    gross_amount: '150000.00',
    commission_percent: '0.00',
    commission_amount: '0.00',
    net_amount: '150000.00',
    status: 'PENDIENTE',
    paid_at: null,
    transfer_reference: '',
    created_at: '2026-11-30T15:00:00Z',
    ...overrides,
  }
}

function respuesta(overrides: Partial<MyPayouts> = {}): MyPayouts {
  return { pending_total: '150000.00', paid_total: '0.00', payout_account: null, results: [liquidacion()], ...overrides }
}

describe('ArtistPayoutsPage («Mis pagos»)', () => {
  beforeEach(() => vi.clearAllMocks())

  it('muestra los totales, cada liquidación y que faltan los datos de pago', async () => {
    mockedGet.mockResolvedValue(respuesta())
    renderWithProviders(<ArtistPayoutsPage />)
    expect(await screen.findByText('Por pagarte')).toBeInTheDocument()
    const totales = screen.getByRole('region', { name: 'Totales' })
    expect(within(totales).getByText(/150\.000/)).toBeInTheDocument()
    expect(screen.getByText('Máscara, Volcán')).toBeInTheDocument()
    expect(screen.getByText(/Orden #ABCD1234 · vendida el 30 de noviembre de 2026$/)).toBeInTheDocument()
    expect(screen.getByText('Pendiente')).toBeInTheDocument()
    expect(screen.getByText(/Todavía no registras tus datos de pago/)).toBeInTheDocument()
    expect(screen.getByRole('link', { name: 'Registrar datos de pago' })).toHaveAttribute('href', '/dashboard/profile')
  })

  it('una pagada dice cuándo y con qué referencia; con comisión, el bruto y el porcentaje', async () => {
    mockedGet.mockResolvedValue(
      respuesta({
        payout_account: { holder_name: 'Ana Pérez', method: 'BANCO', bank_name: 'Bancolombia', account: '•••• 5678' },
        results: [
          liquidacion({
            status: 'PAGADA',
            paid_at: '2026-12-01',
            transfer_reference: 'TRF-9',
            commission_percent: '10.00',
            commission_amount: '15000.00',
            net_amount: '135000.00',
          }),
        ],
      }),
    )
    renderWithProviders(<ArtistPayoutsPage />)
    expect(await screen.findByText('Te pagamos el 1 de diciembre de 2026 · referencia TRF-9')).toBeInTheDocument()
    expect(screen.getByText(/menos 10\.00 % de comisión/)).toBeInTheDocument()
    expect(screen.getByText('Pagada')).toBeInTheDocument()
    expect(screen.getByText('Te transferimos a Bancolombia •••• 5678, a nombre de Ana Pérez.')).toBeInTheDocument()
    expect(screen.getByRole('link', { name: 'Cambiar datos de pago' })).toBeInTheDocument()
  })

  it('con Nequi lo nombra así; sin ventas, explica qué verá', async () => {
    mockedGet.mockResolvedValue(
      respuesta({
        payout_account: { holder_name: 'Ana', method: 'NEQUI', bank_name: '', account: '•••• 4567' },
        results: [],
      }),
    )
    renderWithProviders(<ArtistPayoutsPage />)
    expect(await screen.findByText('Te transferimos a Nequi •••• 4567, a nombre de Ana.')).toBeInTheDocument()
    expect(screen.getByText('Cuando vendas una obra, aquí verás lo que te corresponde.')).toBeInTheDocument()
  })
})
