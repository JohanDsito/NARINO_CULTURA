import { describe, it, expect, vi, beforeEach } from 'vitest'
import { fireEvent, screen, waitFor, within } from '@testing-library/react'
import { toast } from 'sonner'

import { getAdminTransactions, registerTransactionRefund, type AdminTransaction } from '@/api/admin.api'
import AdminTransactionsPage from '@/pages/admin/AdminTransactionsPage'
import { renderWithProviders } from '@/test/render'

vi.mock('@/api/admin.api', () => ({ getAdminTransactions: vi.fn(), registerTransactionRefund: vi.fn() }))
vi.mock('sonner', () => ({ toast: { success: vi.fn(), error: vi.fn() } }))
const mockedGet = vi.mocked(getAdminTransactions)
const mockedRefund = vi.mocked(registerTransactionRefund)

function tx(overrides: Partial<AdminTransaction>): AdminTransaction {
  return {
    id: 't1',
    order_id: 'abcdef12-0000',
    buyer_email: 'comprador@test.com',
    amount: '150000.00',
    currency: 'COP',
    status: 'APROBADO',
    total_amount: '150000.00',
    order_type: 'COMPRA_DIRECTA',
    order_status: 'PAGADA',
    wompi_transaction_id: 'w-1',
    refund_reason: '',
    refund_reference: '',
    refunded_at: null,
    refunded_by: '',
    created_at: '2026-03-05T12:00:00Z',
    ...overrides,
  }
}

const porDevolver = tx({ id: 't9', status: 'POR_REEMBOLSAR', refund_reason: 'REPETIDO', wompi_transaction_id: 'w-9' })

describe('AdminTransactionsPage', () => {
  beforeEach(() => vi.clearAllMocks())

  it('muestra esqueletos y luego la tabla con orden, comprador, tipo, monto, estado y fecha', async () => {
    mockedGet.mockResolvedValue([
      tx({}),
      tx({ id: 't2', order_type: 'SUBASTA', status: 'PENDIENTE', created_at: '' }),
      tx({ id: 't3', status: 'DESCONOCIDO' as AdminTransaction['status'] }),
    ])
    const { container } = renderWithProviders(<AdminTransactionsPage />)
    expect(container.querySelectorAll('.animate-pulse')).toHaveLength(5)
    expect(await screen.findAllByText('#ABCDEF12')).toHaveLength(3)
    expect(mockedGet).toHaveBeenLastCalledWith('')
    expect(screen.getAllByText('comprador@test.com')).toHaveLength(3)
    expect(screen.getAllByText('Directa')).toHaveLength(2)
    expect(screen.getByText('Subasta')).toBeInTheDocument()
    expect(screen.getAllByText(/150\.000/)).toHaveLength(3)
    expect(screen.getByText('Aprobado')).toBeInTheDocument()
    expect(screen.getByText('Pendiente')).toBeInTheDocument()
    expect(screen.getByText('DESCONOCIDO')).toBeInTheDocument()
    expect(screen.getAllByText(/2026/)).toHaveLength(2)
    expect(screen.getByText('—')).toBeInTheDocument()
    expect(screen.getByRole('columnheader', { name: 'Comprador' })).toBeInTheDocument()
    expect(screen.queryByRole('button', { name: 'Registrar el reembolso' })).not.toBeInTheDocument()
  })

  it('sin transacciones muestra el vacío', async () => {
    mockedGet.mockResolvedValue([])
    renderWithProviders(<AdminTransactionsPage />)
    expect(await screen.findByText('No hay transacciones registradas.')).toBeInTheDocument()
  })

  it('un cobro por devolver se ve en la tabla y lleva a la lista para registrar el reembolso', async () => {
    mockedGet.mockResolvedValue([porDevolver, tx({ id: 't4', status: 'REEMBOLSADO', refund_reference: 'RF-7' })])
    renderWithProviders(<AdminTransactionsPage />)
    expect(await screen.findByText('Por reembolsar')).toBeInTheDocument()
    expect(screen.getByText('Ref. RF-7')).toBeInTheDocument()
    fireEvent.click(screen.getByRole('button', { name: 'Registrar el reembolso' }))
    await waitFor(() => expect(mockedGet).toHaveBeenLastCalledWith('POR_DEVOLVER'))
    expect(screen.getByRole('button', { name: 'Por devolver' })).toHaveAttribute('aria-pressed', 'true')
  })

  it('el filtro pide las transacciones de ese estado', async () => {
    mockedGet.mockResolvedValue([])
    renderWithProviders(<AdminTransactionsPage />)
    await screen.findByText('No hay transacciones registradas.')
    fireEvent.click(screen.getByRole('button', { name: 'Rechazadas' }))
    await waitFor(() => expect(mockedGet).toHaveBeenLastCalledWith('RECHAZADO'))
    fireEvent.click(screen.getByRole('button', { name: 'Por devolver' }))
    expect(await screen.findByText('No hay cobros por devolver.')).toBeInTheDocument()
  })

  describe('cobros por devolver', () => {
    async function abrir(filas: AdminTransaction[]) {
      mockedGet.mockResolvedValue(filas)
      renderWithProviders(<AdminTransactionsPage />)
      await screen.findAllByText('#ABCDEF12')
      fireEvent.click(screen.getByRole('button', { name: 'Por devolver' }))
      return within(await screen.findByRole('list', { name: 'Cobros por devolver' }))
    }

    it('dice a quién, cuánto y por qué; sin id de Wompi o sin motivo conocido lo dice igual', async () => {
      const lista = await abrir([
        porDevolver,
        tx({ id: 't8', status: 'MONTO_DISTINTO', refund_reason: '', wompi_transaction_id: '', created_at: '' }),
      ])
      expect(lista.getAllByText(/Devolver .*150\.000 a comprador@test\.com/)).toHaveLength(2)
      expect(lista.getByText(/El pedido ya estaba pagado\. .*transacción de Wompi w-9/)).toBeInTheDocument()
      expect(lista.getByText(/Cobro que no pagó el pedido\. .*Wompi sin id · —/)).toBeInTheDocument()
    })

    it('sin referencia no envía y lo pide', async () => {
      const lista = await abrir([porDevolver])
      fireEvent.click(lista.getByRole('button', { name: 'Registrar el reembolso' }))
      expect(await lista.findByText('Escribe la referencia del reembolso.')).toBeInTheDocument()
      expect(mockedRefund).not.toHaveBeenCalled()
    })

    it('registra el reembolso con la referencia y avisa', async () => {
      mockedRefund.mockResolvedValueOnce({ ...porDevolver, status: 'REEMBOLSADO' })
      const lista = await abrir([porDevolver])
      fireEvent.change(lista.getByLabelText('Referencia del reembolso'), { target: { value: '  RF-1 ' } })
      fireEvent.click(lista.getByRole('button', { name: 'Registrar el reembolso' }))
      await waitFor(() => expect(mockedRefund).toHaveBeenCalledWith('t9', 'RF-1'))
      await waitFor(() =>
        expect(toast.success).toHaveBeenCalledWith('Registramos el reembolso y le avisamos al comprador.'),
      )
    })

    it('si falla dice por qué', async () => {
      mockedRefund.mockRejectedValueOnce({
        isAxiosError: true,
        response: { status: 409, data: { detail: 'Este cobro no está por devolver.' } },
      })
      const lista = await abrir([porDevolver])
      fireEvent.change(lista.getByLabelText('Referencia del reembolso'), { target: { value: 'RF-1' } })
      fireEvent.click(lista.getByRole('button', { name: 'Registrar el reembolso' }))
      await waitFor(() => expect(toast.error).toHaveBeenCalledWith('Este cobro no está por devolver.'))
    })
  })
})
