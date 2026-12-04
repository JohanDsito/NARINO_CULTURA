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
    shipping_amount: '0.00',
    net_amount: '150000.00',
    status: 'PENDIENTE',
    status_display: 'Por pagar',
    release_at: null,
    hold_reason: '',
    paid_at: null,
    transfer_reference: '',
    created_at: '2026-11-30T15:00:00Z',
    ...overrides,
  }
}

function respuesta(overrides: Partial<MyPayouts> = {}): MyPayouts {
  return {
    held_total: '0.00',
    pending_total: '150000.00',
    paid_total: '0.00',
    payout_account: null,
    results: [liquidacion()],
    ...overrides,
  }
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
    expect(screen.getByText('Por pagar')).toBeInTheDocument()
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

  it('una retenida dice por qué y cuándo se libera, y el envío que incluye (V-0037)', async () => {
    mockedGet.mockResolvedValue(
      respuesta({
        held_total: '165000.00',
        pending_total: '0.00',
        results: [
          liquidacion({
            status: 'RETENIDA',
            status_display: 'Retenida',
            shipping_amount: '15000.00',
            net_amount: '165000.00',
            release_at: '2026-12-14',
            hold_reason: 'Se libera el 14 de diciembre, si no hay reclamos.',
          }),
        ],
      }),
    )
    renderWithProviders(<ArtistPayoutsPage />)
    expect(await screen.findByText('Se libera el 14 de diciembre, si no hay reclamos.')).toBeInTheDocument()
    expect(screen.getByText(/· incluye \$\s?15\.000 del envío$/)).toBeInTheDocument()
    expect(screen.getByText('Retenida')).toBeInTheDocument()
    const totales = screen.getByRole('region', { name: 'Totales' })
    expect(within(totales).getByText('Retenido')).toBeInTheDocument()
    expect(within(totales).queryByText(/hasta la entrega/)).not.toBeInTheDocument()
    expect(within(totales).getByText(/165\.000/)).toBeInTheDocument()
  })

  it('un estado que esta versión no conoce se muestra con la etiqueta del backend', async () => {
    mockedGet.mockResolvedValue(
      respuesta({ results: [liquidacion({ status: 'OTRO' as Payout['status'], status_display: 'Otro estado' })] }),
    )
    renderWithProviders(<ArtistPayoutsPage />)
    expect(await screen.findByText('Otro estado')).toBeInTheDocument()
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
