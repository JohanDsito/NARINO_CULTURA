import { describe, it, expect, vi, beforeEach } from 'vitest'
import { fireEvent, screen, waitFor } from '@testing-library/react'
import { toast } from 'sonner'

import { getAdminPayouts, markPayoutPaid, type AdminPayout, type AdminPayouts } from '@/api/payouts.api'
import AdminPayoutsPage from '@/pages/admin/AdminPayoutsPage'
import { renderWithProviders } from '@/test/render'

vi.mock('@/api/payouts.api', () => ({ getAdminPayouts: vi.fn(), markPayoutPaid: vi.fn() }))
vi.mock('sonner', () => ({ toast: { success: vi.fn(), error: vi.fn() } }))
const mockedGet = vi.mocked(getAdminPayouts)
const mockedMark = vi.mocked(markPayoutPaid)

function liquidacion(overrides: Partial<AdminPayout> = {}): AdminPayout {
  return {
    id: 'p1',
    order_id: 'o1',
    order_reference: 'ABCD1234',
    order_type: 'COMPRA_DIRECTA',
    artworks: ['Volcán'],
    gross_amount: '100000.00',
    commission_percent: '0.00',
    commission_amount: '0.00',
    shipping_amount: '0.00',
    net_amount: '100000.00',
    status: 'PENDIENTE',
    status_display: 'Por pagar',
    release_at: null,
    hold_reason: '',
    paid_at: null,
    transfer_reference: '',
    created_at: '2026-11-30T15:00:00Z',
    artist: { id: 'u1', name: 'Ana Pérez', email: 'ana@test.com' },
    payout_account: {
      holder_name: 'Ana Pérez',
      document_type: 'CC',
      document_number: '1085123456',
      method: 'BANCO',
      bank_name: 'Bancolombia',
      account_type: 'AHORROS',
      account_number: '0012345678',
      nequi_phone: '',
    },
    registered_at: null,
    ...overrides,
  }
}

const lista = (results: AdminPayout[]): AdminPayouts => ({
  held_total: '0.00',
  pending_total: '100000.00',
  paid_total: '0.00',
  results,
})

describe('AdminPayoutsPage («Pagos a artistas»)', () => {
  beforeEach(() => vi.clearAllMocks())

  it('empieza por las por pagar, con los datos de pago completos', async () => {
    mockedGet.mockResolvedValue(
      lista([
        liquidacion(),
        liquidacion({
          id: 'p2',
          artist: { id: 'u2', name: 'Luis', email: 'luis@test.com' },
          payout_account: { ...liquidacion().payout_account!, holder_name: 'Luis', document_type: 'PASAPORTE', method: 'NEQUI', nequi_phone: '3001234567' },
        }),
        liquidacion({ id: 'p3', artist: { id: null, name: 'Sin datos', email: '' }, payout_account: null }),
      ]),
    )
    renderWithProviders(<AdminPayoutsPage />)
    expect(await screen.findByText('Ana Pérez · C.C. 1085123456 · Bancolombia · Ahorros 0012345678')).toBeInTheDocument()
    expect(screen.getByText('Luis · Pasaporte 1085123456 · Nequi 3001234567')).toBeInTheDocument()
    expect(screen.getByText('Sin datos de pago: pídeselos al artista antes de pagarle.')).toBeInTheDocument()
    expect(mockedGet).toHaveBeenCalledWith('PENDIENTE')
    expect(screen.getByRole('button', { name: 'Por pagar' })).toHaveAttribute('aria-pressed', 'true')
  })

  it('filtra por estado; «Todas» no manda filtro, y una lista vacía lo dice', async () => {
    mockedGet.mockResolvedValue(lista([]))
    renderWithProviders(<AdminPayoutsPage />)
    expect(await screen.findByText('No hay liquidaciones en esta lista.')).toBeInTheDocument()
    fireEvent.click(screen.getByRole('button', { name: 'Retenidas' }))
    await waitFor(() => expect(mockedGet).toHaveBeenLastCalledWith('RETENIDA'))
    fireEvent.click(screen.getByRole('button', { name: 'Pagadas' }))
    await waitFor(() => expect(mockedGet).toHaveBeenLastCalledWith('PAGADA'))
    fireEvent.click(screen.getByRole('button', { name: 'Todas' }))
    await waitFor(() => expect(mockedGet).toHaveBeenLastCalledWith(undefined))
  })

  it('una pagada muestra fecha y referencia, sin acción; una corriente se muestra «Corriente»', async () => {
    mockedGet.mockResolvedValue(
      lista([
        liquidacion({
          status: 'PAGADA',
          paid_at: '2026-12-01',
          transfer_reference: 'TRF-1',
          payout_account: { ...liquidacion().payout_account!, account_type: 'CORRIENTE' },
        }),
      ]),
    )
    renderWithProviders(<AdminPayoutsPage />)
    expect(await screen.findByText('Pagada el 2026-12-01 · referencia TRF-1')).toBeInTheDocument()
    expect(screen.getByText(/Corriente 0012345678/)).toBeInTheDocument()
    expect(screen.queryByRole('button', { name: 'Marcar pagada' })).not.toBeInTheDocument()
  })

  it('una retenida muestra el envío que incluye y por qué sigue retenida, sin «Marcar pagada»', async () => {
    mockedGet.mockResolvedValue({
      ...lista([
        liquidacion({
          status: 'RETENIDA',
          status_display: 'Retenida',
          shipping_amount: '12000.00',
          net_amount: '112000.00',
          hold_reason: 'Se libera 5 días hábiles después de entregar la obra.',
        }),
        liquidacion({ id: 'p9', status: 'EN_DISPUTA' as AdminPayout['status'], status_display: 'En disputa' }),
      ]),
      held_total: '112000.00',
    })
    renderWithProviders(<AdminPayoutsPage />)
    expect(await screen.findByText(/incluye \$\s?12\.000 del envío/)).toBeInTheDocument()
    expect(screen.getByText('Se libera 5 días hábiles después de entregar la obra.')).toBeInTheDocument()
    // «Retenido» a secas: incluye lo ya entregado que espera el plazo de reclamo (cada renglón dice hasta cuándo)
    expect(screen.getByText(/Retenido:/).textContent).toMatch(/^Retenido: \$\s?112\.000/)
    expect(screen.queryByText(/hasta la entrega/)).not.toBeInTheDocument()
    expect(screen.getByText('Retenida')).toBeInTheDocument()
    expect(screen.getByText('En disputa')).toBeInTheDocument()
    expect(screen.queryByRole('button', { name: 'Marcar pagada' })).not.toBeInTheDocument()
  })

  it('marcar pagada pide la referencia, la registra con la fecha y avisa', async () => {
    mockedGet.mockResolvedValue(lista([liquidacion()]))
    mockedMark.mockResolvedValue(liquidacion({ status: 'PAGADA' }))
    renderWithProviders(<AdminPayoutsPage />)
    fireEvent.click(await screen.findByRole('button', { name: 'Marcar pagada' }))
    const fecha = screen.getByLabelText('Fecha de pago')
    fireEvent.change(fecha, { target: { value: '2026-11-29' } })

    fireEvent.click(screen.getByRole('button', { name: 'Guardar' }))
    expect(screen.getByText('Escribe la referencia de la transferencia.')).toBeInTheDocument()
    expect(mockedMark).not.toHaveBeenCalled()

    fireEvent.change(screen.getByLabelText('Referencia de la transferencia'), { target: { value: '  TRF-77 ' } })
    fireEvent.click(screen.getByRole('button', { name: 'Guardar' }))
    await waitFor(() => expect(mockedMark).toHaveBeenCalledWith('p1', { paid_at: '2026-11-29', transfer_reference: 'TRF-77' }))
    await waitFor(() => expect(toast.success).toHaveBeenCalledWith('Registramos el pago a Ana Pérez.'))
    await waitFor(() => expect(screen.queryByLabelText('Fecha de pago')).not.toBeInTheDocument())
  })

  // En GitHub (navegador en UTC) a las 03:36 UTC ya era el 3; en Colombia, el 2: el backend rechazaba la fecha propuesta
  it('propone como fecha de pago el día de hoy en Colombia, que es también el máximo', async () => {
    vi.useFakeTimers({ now: new Date('2026-12-03T03:36:00Z'), shouldAdvanceTime: true })
    try {
      mockedGet.mockResolvedValue(lista([liquidacion()]))
      renderWithProviders(<AdminPayoutsPage />)
      fireEvent.click(await screen.findByRole('button', { name: 'Marcar pagada' }))
      const fecha = screen.getByLabelText('Fecha de pago')
      expect(fecha).toHaveValue('2026-12-02')
      expect(fecha).toHaveAttribute('max', '2026-12-02')
    } finally {
      vi.useRealTimers()
    }
  })

  it('si el servidor rechaza, lo avisa; cancelar cierra el formulario', async () => {
    mockedGet.mockResolvedValue(lista([liquidacion()]))
    mockedMark.mockRejectedValue(new Error('Esta liquidación ya está marcada como pagada.'))
    renderWithProviders(<AdminPayoutsPage />)
    fireEvent.click(await screen.findByRole('button', { name: 'Marcar pagada' }))
    fireEvent.change(screen.getByLabelText('Referencia de la transferencia'), { target: { value: 'X' } })
    fireEvent.click(screen.getByRole('button', { name: 'Guardar' }))
    await waitFor(() => expect(toast.error).toHaveBeenCalledWith('Esta liquidación ya está marcada como pagada.'))
    fireEvent.click(screen.getByRole('button', { name: 'Cancelar' }))
    expect(screen.queryByLabelText('Fecha de pago')).not.toBeInTheDocument()
    expect(screen.getByRole('button', { name: 'Marcar pagada' })).toBeInTheDocument()
  })

  it('mientras registra el pago, el botón lo dice y queda deshabilitado', async () => {
    mockedGet.mockResolvedValue(lista([liquidacion()]))
    mockedMark.mockReturnValue(new Promise(() => {}))
    renderWithProviders(<AdminPayoutsPage />)
    fireEvent.click(await screen.findByRole('button', { name: 'Marcar pagada' }))
    fireEvent.change(screen.getByLabelText('Referencia de la transferencia'), { target: { value: 'X' } })
    fireEvent.click(screen.getByRole('button', { name: 'Guardar' }))
    expect(await screen.findByRole('button', { name: 'Guardando…' })).toBeDisabled()
  })
})
